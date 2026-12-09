"use strict";
const StudyState=(()=>{
const kind=q=>q.type,points=q=>q.points??1;
function grade(q,a){if(a===undefined)return null;switch(kind(q)){case "development":return null;case "numeric":return typeof a==="number"&&Math.abs(a-q.correct)<=(q.tolerance??0)+Number.EPSILON;case "multiple":return Array.isArray(a)&&a.length===q.correct.length&&new Set(a).size===a.length&&q.correct.every(x=>a.includes(x));default:return a===q.correct}}
function collectResult(qs,getAnswer,getOutcome){const result={total:qs.length,answered:0,correct:0,wrong:0,unanswered:0,pending:0,earned:0,possible:0,units:new Map()};for(const q of qs){const present=getAnswer(q)!==undefined,g=present?getOutcome(q):null;const name=q.subject+" / "+q.unit;let u=result.units.get(name);if(!u){u={name,earned:0,possible:0,pending:0};result.units.set(name,u)}if(present)result.answered++;if(!present)result.unanswered++;else if(g===null){result.pending++;u.pending++;continue}else if(g)result.correct++;else result.wrong++;result.possible+=points(q);u.possible+=points(q);if(g===true){result.earned+=points(q);u.earned+=points(q)}}return result}
function toggleAnswer(type,previous,index){return type==="multiple"?(Array.isArray(previous)&&previous.includes(index)?previous.filter(x=>x!==index):[...(Array.isArray(previous)?previous:[]),index]):index}
function isSelected(type,answer,index){return type==="multiple"?Array.isArray(answer)&&answer.includes(index):answer===index}
function roomCanApply(current,next){const order={waiting:0,active:1,finished:2};return !!next&&order[next.status]>=order[current.status]&&next.current_question>=current.current_question}
async function readPages(fetchPage,size=500){const rows=[];for(let offset=0;;offset+=size){const result=await fetchPage(offset,offset+size-1);if(result.error)throw result.error;if(!Array.isArray(result.data))throw Error("No se pudieron cargar los resultados.");rows.push(...result.data);if(result.data.length<size)return rows}}
function createReviewCache(limit=50){const cached=new Map(),pending=new Map();return {get(key,run){if(cached.has(key))return Promise.resolve(cached.get(key));if(pending.has(key))return pending.get(key);const task=Promise.resolve().then(run).then(value=>{if(cached.size>=limit)cached.delete(cached.keys().next().value);cached.set(key,value);return value}).finally(()=>pending.delete(key));pending.set(key,task);return task}}}
return {grade,collectResult,toggleAnswer,isSelected,roomCanApply,readPages,createReviewCache};
})();
if(typeof module!=="undefined"&&module.exports)module.exports=StudyState;
