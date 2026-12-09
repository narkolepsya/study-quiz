"use strict";
(()=>{
const $=id=>document.getElementById(id),key="sq-music";
function normalize(value){
 let raw=String(value).trim();if(raw.startsWith("<")){const template=document.createElement("template");template.innerHTML=raw;const frames=template.content.querySelectorAll("iframe");if(frames.length!==1)throw Error("Pega un solo reproductor de Spotify.");raw=frames[0].getAttribute("src")||""}
 let u;try{u=new URL(raw)}catch{throw Error("Enlace de Spotify inválido.")}
 if(u.protocol!=="https:"||u.hostname!=="open.spotify.com"||u.port||u.username||u.password)throw Error("Solo se aceptan enlaces oficiales de Spotify.");
 const m=u.pathname.match(/^\/(?:intl-[a-zA-Z-]+\/)?(?:embed\/)?(track|album|playlist)\/([A-Za-z0-9]{22})\/?$/);
 if(!m)throw Error("Usa una canción, álbum o playlist de Spotify.");
 return "https://open.spotify.com/embed/"+m[1]+"/"+m[2];
}
let state={enabled:false,url:""};try{const saved=JSON.parse(localStorage.getItem(key)||"null");if(saved?.url)state={enabled:saved.enabled===true,url:normalize(saved.url)}}catch{}
const dock=$("spotifyDock"),frame=$("spotifyFrame"),toggle=$("spotifyToggle");
function save(){try{localStorage.setItem(key,JSON.stringify(state))}catch{$("spotifyNotice").textContent="No se pudo guardar la preferencia en este navegador."}}
let controller=null,apiPromise=null,session=0,currentURI="",playing=false,artRequest=null;
const colors=new Map();
const time=ms=>Math.floor(ms/60000)+":"+String(Math.floor(ms/1000)%60).padStart(2,"0");
function showPlaying(){const b=$("musicPlay");b.textContent=playing?"Ⅱ":"▶";b.setAttribute("aria-label",playing?"Pausar":"Reproducir")}
function minimize(){const b=$("musicBody");b.hidden=!b.hidden;$("spotifyMinimize").setAttribute("aria-expanded",String(!b.hidden));$("spotifyMinimize").textContent=b.hidden?"+":"−"}
$("musicPlay").onclick=()=>{if(controller)try{controller.togglePlay()}catch{$("musicOfficial").open=true}};
function animate(){showPlaying();dock.classList.toggle("music-playing",playing&&!document.hidden&&!dock.hidden)}
document.addEventListener("visibilitychange",animate);
function resetTint(){$("musicProgress").setAttribute("aria-valuenow","0");$("musicProgress").style.setProperty("--music-position","0%");dock.style.removeProperty("--music-tint");dock.style.removeProperty("--music-border")}
async function artwork(uri,token){
 if(!/^spotify:(track|album|playlist):[A-Za-z0-9]{22}$/.test(uri)||uri===currentURI)return;
 currentURI=uri;if(artRequest)artRequest.abort();resetTint();const [,kind,trackId]=uri.split(":");$("musicTrack").href="https://open.spotify.com/"+kind+"/"+trackId;$("musicTrack").textContent=kind==="track"?"Canción de Spotify":kind==="album"?"Álbum":"Playlist";$("musicKind").textContent=kind==="track"?"Canción":kind==="album"?"Álbum":"Playlist";$("musicCover").hidden=true;$("musicPlaceholder").hidden=false;
 const apply=meta=>{if(token!==session||currentURI!==uri)return;$("musicTrack").textContent=meta.title||$("musicTrack").textContent;if(meta.url){$("musicCover").src=meta.url;$("musicCover").hidden=false;$("musicPlaceholder").hidden=true}if(meta.color){dock.style.setProperty("--music-tint",meta.color);dock.style.setProperty("--music-border",meta.color)}};
 if(colors.has(uri)){apply(colors.get(uri));return}
 const abort=new AbortController();artRequest=abort;const timeout=setTimeout(()=>abort.abort(),6500);
 try{const [,type,id]=uri.split(":");const response=await fetch("https://open.spotify.com/oembed?url="+encodeURIComponent("https://open.spotify.com/"+type+"/"+id),{signal:abort.signal,credentials:"omit"});if(!response.ok)throw Error();const data=await response.json(),u=new URL(data.thumbnail_url);
 if(u.protocol!=="https:"||!["i.scdn.co","mosaic.scdn.co","image-cdn-ak.spotifycdn.com"].includes(u.hostname))throw Error();
 const meta={title:typeof data.title==="string"?data.title:"",url:u.href,color:null};apply(meta);colors.set(uri,meta);const image=new Image();image.crossOrigin="anonymous";image.src=u.href;await image.decode();if(abort.signal.aborted||token!==session)return;
 const canvas=document.createElement("canvas");canvas.width=canvas.height=12;const ctx=canvas.getContext("2d",{willReadFrequently:true});ctx.drawImage(image,0,0,12,12);const px=ctx.getImageData(0,0,12,12).data;
 let r=0,g=0,b=0,w=0;for(let i=0;i<px.length;i+=4){if(px[i+3]<128)continue;const weight=1+(Math.max(px[i],px[i+1],px[i+2])-Math.min(px[i],px[i+1],px[i+2]))/64;r+=px[i]*weight;g+=px[i+1]*weight;b+=px[i+2]*weight;w+=weight}
 if(!w)throw Error();const color="rgb("+[r,g,b].map(v=>Math.round(v/w)).join(" ")+")";if(colors.size>=40)colors.delete(colors.keys().next().value);meta.color=color;colors.set(uri,meta);apply(meta)
 }catch{if(!abort.signal.aborted&&token===session&&currentURI===uri)resetTint()}finally{clearTimeout(timeout)}
}
function close(){session++;if(artRequest)artRequest.abort();currentURI="";playing=false;$("musicPlay").disabled=true;$("musicCover").removeAttribute("src");$("musicCover").hidden=true;$("musicPlaceholder").hidden=false;animate();resetTint();try{controller?.destroy()}catch{}controller=null;frame.replaceChildren();dock.hidden=true;toggle.setAttribute("aria-expanded","false");$("musicStatus").textContent="Spotify · Reproducción individual"}
function sync(){ $("spotifyEnabled").checked=state.enabled;$("spotifySettings").hidden=!state.enabled;toggle.hidden=!state.enabled||!state.url;if(toggle.hidden)close()}
function getAPI(){if(apiPromise)return apiPromise;apiPromise=new Promise((resolve,reject)=>{const script=document.createElement("script");const timeout=setTimeout(()=>{script.remove();reject(Error("Tiempo de espera"))},6000);window.onSpotifyIframeApiReady=api=>{clearTimeout(timeout);resolve(api)};script.src="https://open.spotify.com/embed/iframe-api/v1";script.async=true;script.onerror=()=>{clearTimeout(timeout);script.remove();reject(Error("Spotify no disponible"))};document.head.append(script)}).catch(e=>{apiPromise=null;throw e});return apiPromise}
function basic(url){const f=document.createElement("iframe");f.src=url;f.title="Reproductor oficial de Spotify";f.allow="autoplay; clipboard-write; encrypted-media; fullscreen; picture-in-picture";f.allowFullscreen=true;f.referrerPolicy="strict-origin-when-cross-origin";f.width="100%";f.height=new URL(url).pathname.includes("/track/")?"152":"352";frame.replaceChildren(f);$("musicStatus").textContent="Spotify · Visualización dinámica no disponible"}
async function open(){if(!state.enabled||!state.url)return;dock.hidden=false;frame.hidden=false;$("musicBody").hidden=false;$("musicOfficial").open=true;$("spotifyMinimize").setAttribute("aria-expanded","true");$("spotifyMinimize").textContent="−";toggle.setAttribute("aria-expanded","true");const token=++session,url=state.url;const [,type,id]=new URL(url).pathname.match(/^\/embed\/(track|album|playlist)\/([A-Za-z0-9]{22})$/);const uri="spotify:"+type+":"+id;$("musicExternal").href="https://open.spotify.com/"+type+"/"+id;const host=document.createElement("div");frame.replaceChildren(host);$("musicStatus").textContent="Cargando Spotify…";artwork(uri,token);
 try{const api=await getAPI();if(token!==session)return;let settled=false;const deadline=setTimeout(()=>{if(token!==session||settled)return;settled=true;basic(url)},6000);api.createController(host,{uri,width:Math.max(240,Math.floor(frame.getBoundingClientRect().width)),height:type==="track"?152:352},c=>{if(token!==session||settled){try{c.destroy()}catch{}return}settled=true;clearTimeout(deadline);controller=c;$("musicPlay").disabled=false;const iframe=frame.querySelector("iframe");if(iframe){iframe.title="Reproductor oficial de Spotify";iframe.allow="autoplay; clipboard-write; encrypted-media; fullscreen; picture-in-picture"}$("musicStatus").textContent="Spotify · En pausa";c.addListener("playback_started",e=>{if(token!==session)return;playing=true;animate();artwork(e.data?.playingURI||uri,token);$("musicStatus").textContent="Spotify · Reproduciendo"});c.addListener("playback_update",e=>{if(token!==session)return;const d=e.data||{};if(Number.isFinite(d.position)&&Number.isFinite(d.duration)&&d.duration>0){$("musicElapsed").textContent=time(d.position);$("musicDuration").textContent=time(d.duration);const percent=Math.max(0,Math.min(100,d.position/d.duration*100));$("musicProgress").style.setProperty("--music-position",percent+"%");$("musicProgress").setAttribute("aria-valuenow",String(Math.round(percent)))}const next=d.isPaused===false&&!d.isBuffering;if(next!==playing){playing=next;animate();$("musicStatus").textContent="Spotify · "+(playing?"Reproduciendo":d.isBuffering?"Cargando":"En pausa")}if(d.playingURI)artwork(d.playingURI,token)})})}catch{if(token===session)basic(url)}
}
$("spotifySource").value=state.url;sync();
$("spotifyEnabled").onchange=()=>{state.enabled=$("spotifyEnabled").checked;save();sync()};
$("spotifySave").onclick=()=>{try{const url=normalize($("spotifySource").value);if(url!==state.url)close();state={enabled:true,url};$("spotifySource").value=url;$("spotifyNotice").textContent="Reproductor guardado. Ábrelo con el botón de música de la barra superior.";save();sync()}catch(e){$("spotifyNotice").textContent=e.message}};
$("spotifyRemove").onclick=()=>{state={enabled:false,url:""};$("spotifySource").value="";save();sync()};
toggle.onclick=()=>{if(dock.hidden)open();else minimize()};
$("spotifyMinimize").onclick=minimize;
$("spotifyClose").onclick=close;
})();