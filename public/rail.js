"use strict";
const StudyRail=(()=>{
function reduce(s,event){switch(event){case "enter":return {...s,hover:true};case "leave":return {...s,hover:false};case "keyboard":return {...s,keyboard:true};case "focusout":case "pointer":return {...s,keyboard:false};case "toggle":return {pinned:!s.pinned,hover:false,keyboard:false};case "dismiss":return {...s,hover:false,keyboard:false};default:return s}}
function expanded(s,desktop=true){return desktop&&(s.pinned||s.hover||s.keyboard)}
function mount(rail,toggle,pinned,save){let s={pinned,hover:false,keyboard:false};const desktop=matchMedia("(min-width:761px)"),mouse=matchMedia("(hover:hover) and (pointer:fine)");
function dispatch(event){s=reduce(s,event);rail.classList.toggle("rail-peek",desktop.matches&&(s.hover||s.keyboard));document.body.classList.toggle("rail-pinned",s.pinned);toggle.setAttribute("aria-pressed",String(s.pinned));toggle.setAttribute("aria-expanded",String(expanded(s,desktop.matches)));toggle.setAttribute("aria-label",s.pinned?"Desfijar barra lateral":"Fijar barra lateral");toggle.title=s.pinned?"Desfijar barra lateral":"Fijar barra lateral"}
const dismiss=()=>dispatch("dismiss");toggle.onclick=()=>{dispatch("toggle");save(s.pinned)};
rail.addEventListener("pointerenter",e=>{if(e.pointerType==="mouse"&&mouse.matches&&desktop.matches)dispatch("enter")});
rail.addEventListener("pointerleave",()=>dispatch("leave"));rail.addEventListener("pointerdown",()=>dispatch("pointer"));
rail.addEventListener("focusin",e=>{if(e.target.matches(":focus-visible"))dispatch("keyboard")});
rail.addEventListener("focusout",e=>{if(!rail.contains(e.relatedTarget))dispatch("focusout")});
rail.addEventListener("keydown",e=>{if(e.key==="Escape"&&!s.pinned){e.preventDefault();dismiss()}else if(e.key==="Tab")dispatch("keyboard")});
document.addEventListener("pointerdown",e=>{if(!rail.contains(e.target))dismiss()});
desktop.addEventListener("change",dismiss);mouse.addEventListener("change",dismiss);window.addEventListener("blur",dismiss);dispatch("dismiss");return {dismiss}}
return {reduce,expanded,mount}})();
if(typeof module!=="undefined"&&module.exports)module.exports=StudyRail;