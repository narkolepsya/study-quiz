"use strict";
const test=require("node:test"),assert=require("node:assert/strict"),handler=require("../api/study-ai.js");
test("review endpoint validates access, reserves quota and returns structured feedback without real network calls",async()=>{
 const oldFetch=global.fetch,env={...process.env};let calls=[];
 const invoke=async(req)=>{const res={code:0,payload:null,setHeader(){},status(n){this.code=n;return this},json(v){this.payload=v;return this}};await handler(req,res);return res};
 try{
 Object.assign(process.env,{STUDY_AI_ACCESS_CODE:"test-access-code-123",SUPABASE_URL:"https://example.invalid",SUPABASE_SERVICE_ROLE_KEY:"test-only",OPENAI_API_KEY:"test-only",STUDY_AI_MODEL:"test-model",GEMINI_API_KEY:"test-only",GEMINI_MODEL:"test-model"});
 global.fetch=async(url,opts)=>{calls.push({url,body:JSON.parse(opts.body)});if(url.includes("/rpc/reserve_study_ai"))return {ok:true,json:async()=>true};return {ok:true,json:async()=>({status:"completed",output:[{content:[{type:"output_text",text:JSON.stringify({verdict:"Parcial",strengths:["Concepto correcto"],missing:["Falta justificar"],errors:[],improvement:"Explica el cálculo."})}]}]})}};
 const available=await invoke({method:"GET"});assert.ok(available.payload.available.includes("openai"));assert.ok(!available.payload.available.includes("gemini"));
 const body={action:"review",provider:"openai",prompt:"Ejercicio y razonamiento de prueba."};
 const denied=await invoke({method:"POST",headers:{"x-study-access":"wrong"},body});assert.equal(denied.code,403);assert.equal(calls.length,0);
 const disabled=await invoke({method:"POST",headers:{"x-study-access":"test-access-code-123"},body:{...body,provider:"gemini"}});assert.equal(disabled.code,503);assert.equal(calls.length,0);
 const good=await invoke({method:"POST",headers:{"x-study-access":"test-access-code-123"},body});assert.equal(good.code,200);assert.equal(good.payload.result.verdict,"Parcial");assert.equal(calls.length,2);assert.equal(calls[0].body.p_units,1);assert.equal(calls[1].body.store,false);
 global.fetch=async()=>({ok:true,json:async()=>false});const exhausted=await invoke({method:"POST",headers:{"x-study-access":"test-access-code-123"},body});assert.equal(exhausted.code,429);
 }finally{global.fetch=oldFetch;for(const key of Object.keys(process.env))if(!(key in env))delete process.env[key];Object.assign(process.env,env)}
});

test("personal OpenAI requests use only supplied authorized key and fixed endpoint; Gemini remains disabled",async()=>{
 const old=global.fetch,env={...process.env};const calls=[];
 const invoke=async(req)=>{const res={code:0,payload:null,setHeader(){},status(n){this.code=n;return this},json(v){this.payload=v;return this}};await handler(req,res);return res};
 try{
 delete process.env.STUDY_AI_ACCESS_CODE;delete process.env.SUPABASE_URL;delete process.env.SUPABASE_SERVICE_ROLE_KEY;
 global.fetch=async(url,opts)=>{calls.push({url,headers:opts.headers,body:JSON.parse(opts.body)});if(url.endsWith("/moderations"))return {ok:true,json:async()=>({results:[{flagged:false}]})};return {ok:true,json:async()=>({status:"completed",output:[{content:[{type:"output_text",text:JSON.stringify({verdict:"Completa",strengths:["Bien"],missing:[],errors:[],improvement:"Continúa."})}]}]})}};
 const body={action:"review",provider:"openai-personal",prompt:"Explica la memoria caché."};
 assert.equal((await invoke({method:"POST",headers:{},body})).code,400);assert.equal(calls.length,0);
 const token="test-personal-key-123456";
 const good=await invoke({method:"POST",headers:{"x-study-personal-key":token},body});assert.equal(good.code,200);assert.equal(calls.length,3);
 assert.ok(calls.every(c=>c.url.startsWith("https://api.openai.com/v1/")&&c.headers.Authorization==="Bearer "+token));assert.equal(calls[1].body.store,false);assert.equal(calls[1].body.model,"gpt-4.1-mini");
 assert.equal((await invoke({method:"POST",headers:{"x-study-personal-key":token},body:{...body,provider:"gemini"}})).code,503);assert.equal(calls.length,3);
 assert.ok(!JSON.stringify(good.payload).includes(token));
 global.fetch=async()=>({ok:true,json:async()=>({results:[{flagged:true}]})});assert.equal((await invoke({method:"POST",headers:{"x-study-personal-key":token},body})).code,502);
 }finally{global.fetch=old;for(const key of Object.keys(process.env))if(!(key in env))delete process.env[key];Object.assign(process.env,env)}
});
