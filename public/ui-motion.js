"use strict";
(()=>{const root=document.documentElement,reduce=matchMedia("(prefers-reduced-motion: reduce)");
const allowed=()=>!root.classList.contains("no-motion")&&!reduce.matches&&!document.hidden;
const running=new Set();let lastPanelKey="";
function animate(node,frames,options){if(!allowed()||!node?.animate)return;const a=node.animate(frames,options);running.add(a);a.finished.catch(()=>{}).finally(()=>running.delete(a));}
function cancel(){for(const a of running)a.cancel();running.clear()}
reduce.addEventListener("change",()=>{if(!allowed())cancel()});document.addEventListener("visibilitychange",()=>{if(document.hidden)cancel()});
new MutationObserver(()=>{if(!allowed())cancel()}).observe(root,{attributes:true,attributeFilter:["class"]});
for(const id of ["landing","library","workspace"]){const node=document.getElementById(id);new MutationObserver(()=>{if(node.hidden)return;animate(node,[{opacity:.45,transform:"translateY(7px)"},{opacity:1,transform:"translateY(0)"}],{duration:230,easing:"cubic-bezier(.2,.8,.2,1)"})}).observe(node,{attributes:true,attributeFilter:["hidden"]})}
const panel=document.getElementById("panel");
new MutationObserver(()=>{const heading=panel.querySelector("h1"),active=panel.querySelector(".nav button.active"),key=(heading?.textContent||"")+"|"+(active?.textContent||"");if(!heading||key===lastPanelKey)return;lastPanelKey=key;animate(heading,[{opacity:.4,transform:"translateY(5px)"},{opacity:1,transform:"translateY(0)"}],{duration:190,easing:"ease-out"})}).observe(panel,{childList:true});
const cards=document.getElementById("bankCards");new MutationObserver(()=>{[...cards.querySelectorAll(".bank-card")].slice(0,8).forEach((c,i)=>animate(c,[{opacity:.3,transform:"translateY(8px)"},{opacity:1,transform:"translateY(0)"}],{duration:240,delay:i*30,easing:"cubic-bezier(.2,.8,.2,1)",fill:"backwards"}))}).observe(cards,{childList:true});
})();