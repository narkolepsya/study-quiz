"use strict";
const test=require("node:test"),assert=require("node:assert/strict"),{reduce,expanded}=require("../public/rail.js");
const initial=()=>({pinned:false,hover:false,keyboard:false});
test("hover and destination click collapse transient rail",()=>{let s=reduce(initial(),"enter");assert.equal(expanded(s),true);s=reduce(s,"dismiss");assert.equal(expanded(s),false);assert.equal(expanded(reduce(s,"enter")),true)});
test("keyboard focus is independent from pointer focus",()=>{let s=reduce(initial(),"keyboard");assert.equal(expanded(s),true);s=reduce(s,"pointer");assert.equal(expanded(s),false)});
test("pin remains expanded after navigation and pointer exit",()=>{let s=reduce(initial(),"toggle");s=reduce(reduce(s,"dismiss"),"leave");assert.equal(expanded(s),true);assert.equal(expanded(reduce(s,"toggle")),false)});
test("mobile does not open desktop overlay",()=>assert.equal(expanded(reduce(initial(),"toggle"),false),false));
test("outside focus and pointer exit collapse",()=>{assert.equal(expanded(reduce(reduce(initial(),"keyboard"),"focusout")),false);assert.equal(expanded(reduce(reduce(initial(),"enter"),"leave")),false)});
