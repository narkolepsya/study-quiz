"use strict";
(()=>{
const $=id=>document.getElementById(id),key="sq-music";
function normalize(value){
 let raw=String(value).trim();if(raw.startsWith("<")){const doc=new DOMParser().parseFromString(raw,"text/html");const frames=doc.querySelectorAll("iframe");if(frames.length!==1)throw Error("Pega un solo reproductor de Spotify.");raw=frames[0].getAttribute("src")||""}
 let u;try{u=new URL(raw)}catch{throw Error("Enlace de Spotify inválido.")}
 if(u.protocol!=="https:"||u.hostname!=="open.spotify.com"||u.port||u.username||u.password)throw Error("Solo se aceptan enlaces oficiales de Spotify.");
 const m=u.pathname.match(/^\/(?:intl-[a-zA-Z-]+\/)?(?:embed\/)?(track|album|playlist)\/([A-Za-z0-9]{22})\/?$/);
 if(!m)throw Error("Usa una canción, álbum o playlist de Spotify.");
 return "https://open.spotify.com/embed/"+m[1]+"/"+m[2];
}
let state={enabled:false,url:""};try{const saved=JSON.parse(localStorage.getItem(key)||"null");if(saved?.url)state={enabled:saved.enabled===true,url:normalize(saved.url)}}catch{}
const dock=$("spotifyDock"),frame=$("spotifyFrame"),toggle=$("spotifyToggle");
function save(){try{localStorage.setItem(key,JSON.stringify(state))}catch{$("spotifyNotice").textContent="No se pudo guardar la preferencia en este navegador."}}
function close(){frame.replaceChildren();dock.hidden=true;toggle.setAttribute("aria-expanded","false")}
function sync(){ $("spotifyEnabled").checked=state.enabled;$("spotifySettings").hidden=!state.enabled;toggle.hidden=!state.enabled||!state.url;if(toggle.hidden)close()}
function open(){if(!state.enabled||!state.url)return;if(!frame.firstChild){const f=document.createElement("iframe");f.src=state.url;f.title="Reproductor oficial de Spotify";f.allow="encrypted-media; fullscreen; picture-in-picture";f.referrerPolicy="strict-origin-when-cross-origin";f.width="100%";f.height="152";f.loading="lazy";frame.append(f)}dock.hidden=false;frame.hidden=false;$("spotifyMinimize").setAttribute("aria-expanded","true");$("spotifyMinimize").textContent="−";toggle.setAttribute("aria-expanded","true")}
$("spotifySource").value=state.url;sync();
$("spotifyEnabled").onchange=()=>{state.enabled=$("spotifyEnabled").checked;save();sync()};
$("spotifySave").onclick=()=>{try{const url=normalize($("spotifySource").value);if(url!==state.url)close();state={enabled:true,url};$("spotifySource").value=url;$("spotifyNotice").textContent="Reproductor guardado. Ábrelo con el botón de música de la barra superior.";save();sync()}catch(e){$("spotifyNotice").textContent=e.message}};
$("spotifyRemove").onclick=()=>{state={enabled:false,url:""};$("spotifySource").value="";save();sync()};
toggle.onclick=()=>{if(dock.hidden)open();else{frame.hidden=!frame.hidden;$("spotifyMinimize").setAttribute("aria-expanded",String(!frame.hidden));$("spotifyMinimize").textContent=frame.hidden?"+":"−"}};
$("spotifyMinimize").onclick=()=>{frame.hidden=!frame.hidden;$("spotifyMinimize").setAttribute("aria-expanded",String(!frame.hidden));$("spotifyMinimize").textContent=frame.hidden?"+":"−"};
$("spotifyClose").onclick=close;
})();