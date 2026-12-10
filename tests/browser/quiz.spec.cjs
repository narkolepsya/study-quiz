const {test,expect}=require("@playwright/test");
const AxeBuilder=require("@axe-core/playwright").default;
const fixture=require("../fixtures/architecture.json");
test.beforeEach(async({page})=>{
 await page.route("https://**/*",route=>route.abort());
 await page.addInitScript(questions=>{localStorage.setItem("sq-personalization",JSON.stringify({motion:false}));if(!localStorage.getItem("sq-collections"))localStorage.setItem("sq-collections",JSON.stringify([{id:"test-fixture",name:"Arquitectura de prueba",questions}]));},Array.isArray(fixture)?fixture:fixture.questions);
 await page.goto("/");
 await page.locator("#libraryLoading").waitFor({state:"hidden"});
});
async function library(page){await page.locator('#appRail [data-destination="library"]').click();await expect(page.locator("#library")).toBeVisible();await expect(page.locator("#bankCards .bank-card").first()).toBeVisible()}
async function noOverflow(page){const v=await page.evaluate(()=>({scroll:document.documentElement.scrollWidth,width:document.documentElement.clientWidth}));expect(v.scroll).toBeLessThanOrEqual(v.width+1)}
test("sidebar dismisses after navigation",async({page})=>{await page.setViewportSize({width:1280,height:800});const rail=page.locator("#appRail");await page.bringToFront();await page.mouse.move(900,400);await expect(rail).not.toHaveClass(/rail-peek/);await rail.locator("#railToggle").hover();await expect(rail).toHaveClass(/rail-peek/);await library(page);await page.mouse.move(900,400);await expect(rail).not.toHaveClass(/rail-peek/);await noOverflow(page)});
test("settings and library fit desktop and mobile widths",async({page})=>{for(const width of [390,768,1280]){await page.setViewportSize({width,height:820});await library(page);await noOverflow(page);await page.locator('#appRail [data-destination="settings"]').click();await expect(page.locator("#settingsDialog")).toBeVisible();await noOverflow(page);await page.locator("#doneSettings").click()}});
test("individual quiz selection and final results",async({page})=>{await library(page);await page.locator("#bankCards .bank-card").first().getByRole("button",{name:"Personalizar sesión"}).click();await page.locator("#count").fill("1");await page.locator("#shuffle").uncheck();await page.locator("#start").click();const option=page.locator("#panel .option").first();if(await option.count()){await option.click();await expect(option).toHaveAttribute("aria-pressed","true")}else{const field=page.locator("#panel input, #panel textarea").first();await field.fill("1")}const why=page.locator("#panel .reason-block textarea");if(await why.count())await why.fill("Explicación de prueba.");page.on("dialog",d=>d.accept());await page.locator('#panel [data-shortcut="next"]').click();if(!await page.locator(".result-overview").count())await page.locator('#panel [data-shortcut="next"]').click();await expect(page.locator(".result-overview")).toBeVisible();await noOverflow(page)});
test("axe audit of library",async({page},info)=>{await library(page);const result=await new AxeBuilder({page}).withTags(["wcag2a","wcag2aa","wcag21aa"]).analyze();await info.attach("axe-library.json",{body:JSON.stringify(result.violations,null,2),contentType:"application/json"});expect(result.violations.map(x=>({id:x.id,impact:x.impact}))).toEqual([])});

test("room form validates before opening a Supabase session",async({page})=>{
 await library(page);
 let calls=0;page.on("request",req=>{if(new URL(req.url()).pathname==="/api/supabase-config")calls++});
 await page.locator('#appRail [data-destination="friends"]').click();
 await expect(page.locator("#roomSetup")).toBeVisible();
 await expect(page.locator("#roomName")).toHaveValue("");
 await expect(page.locator("#roomBank")).toHaveValue("");
 await page.locator("#roomAlias").fill("Estudiante");
 await page.locator("#roomName").fill("Sala de prueba");
 await page.locator("#createRoom").click();
 await expect(page.locator("#roomMessage")).toContainText("Selecciona un banco");
 await expect(page.locator("#roomBank")).toBeFocused();
 await page.locator("#roomCode").fill("ABC");
 await page.locator("#joinRoom").click();
 await expect(page.locator("#roomMessage")).toContainText("código de invitación válido");
 expect(calls).toBe(0);
 await noOverflow(page);
});
test("profile persists without requiring an account",async({page})=>{
 await library(page);
 await page.locator("#profileLink").click();
 await expect(page.locator("#profileDialog")).toBeVisible();
 await page.locator("#profileName").fill("Estudiante de prueba");
 await page.locator("#profileForm").getByRole("button",{name:"Guardar perfil"}).click();
 await expect(page.locator("#profileDialog")).not.toBeVisible();
 await expect(page.locator("#greeting")).toContainText("Estudiante de prueba");
 await page.reload();
 await library(page);
 await expect(page.locator("#greeting")).toContainText("Estudiante de prueba");
});
test("room setup fits narrow screens",async({page})=>{
 for(const width of [390,768,1280]){
  await page.setViewportSize({width,height:820});
  await library(page);
  await page.locator('#appRail [data-destination="friends"]').click();
  await expect(page.locator("#roomSetup")).toBeVisible();
  await noOverflow(page);
  await page.locator("#closeFriends").click();
  await expect(page.locator("#library")).toBeVisible();
 }
});

test("shared editor creates a numeric bank and reopens it",async({page})=>{
 await library(page);await page.locator("#addQuiz").click();await expect(page.locator("#bankEditor")).toBeVisible();
 await page.locator("#editorName").fill("Banco de prueba");await page.locator("#editorNew").click();
 const q=page.locator("#editorQuestion");await q.getByLabel("Materia",{exact:true}).fill("Matemática");await q.getByLabel("Unidad",{exact:true}).fill("Números");await q.getByLabel("Pregunta que se debe responder",{exact:true}).fill("¿Cuánto es 2+2?");await q.getByLabel("Tipo de pregunta").selectOption("numeric");await q.getByLabel("Respuesta numérica").fill("4");await q.getByLabel("Tolerancia").fill("0");
 await page.locator("#editorSave").click();await expect(page.locator("#bankEditor")).not.toBeVisible();const card=page.locator("#bankCards .bank-card").filter({hasText:"Banco de prueba"});await expect(card).toBeVisible();await card.locator("summary").click();await card.getByRole("button",{name:"Editar preguntas"}).click();await expect(q.getByLabel("Respuesta numérica")).toHaveValue("4");const before=await page.evaluate(()=>JSON.parse(localStorage.getItem("sq-collections")).find(b=>b.name==="Banco de prueba").questions[0].id);await page.locator("#editorSave").click();await expect(page.locator("#bankEditor")).not.toBeVisible();const after=await page.evaluate(()=>JSON.parse(localStorage.getItem("sq-collections")).find(b=>b.name==="Banco de prueba").questions[0].id);expect(after).toBe(before);
});
test("quick settings synchronize with full configuration",async({page})=>{
 await library(page);await page.locator("#quickSettings").click();await expect(page.locator("#quickPanel")).toBeVisible();await page.locator("#quickPalette").getByRole("button",{name:"Salvia"}).click();await expect(page.locator("html")).toHaveAttribute("data-palette","sage");await page.locator("#quickReading [data-size=large]").click();await page.locator("#quickFullSettings").click();await expect(page.locator("#settingsDialog")).toBeVisible();await expect(page.locator("#readingSize")).toHaveValue("large");await expect(page.locator("#palette")).toHaveValue("sage");await expect(page.locator("#quickPanel")).not.toBeVisible();await noOverflow(page);
});

test("quick panel matches rendered semantic colors and saves visual references",async({page},info)=>{
 await library(page);await page.setViewportSize({width:1280,height:900});await page.evaluate(()=>{prefs.theme="dark";prefs.palette="rose";prefs.colorIntensity="neutral";prefs.volume=100;prefs.sounds=true;prefs.motion=true;syncSettings();applyPrefs()});
 await page.locator("#quickSettings").click();const panel=page.locator("#quickPanel");await expect(panel).toBeVisible();
 const assertColors=async()=>{await expect.poll(async()=>{const data=await page.evaluate(()=>{const root=getComputedStyle(document.documentElement),b=document.getElementById("quickTheme"),a=document.getElementById("quickAudio"),s=document.querySelector("#quickPalette [aria-pressed=true]");const color=v=>{const n=document.createElement("span");n.style.color=v;document.body.append(n);const c=getComputedStyle(n).color;n.remove();return c};return {actual:getComputedStyle(a).backgroundColor,ink:getComputedStyle(a).color,swatch:getComputedStyle(s).backgroundColor,accent:color(root.getPropertyValue("--accent")),on:color(root.getPropertyValue("--primary-text")),range:document.getElementById("quickVolume").style.getPropertyValue("--range-fill"),theme:b.getAttribute("aria-pressed")}});return {background:data.actual===data.accent,text:data.ink===data.on,swatch:data.swatch===data.accent,range:data.range};},{message:"Rendered panel must match the current theme after transitions"}).toEqual({background:true,text:true,swatch:true,range:"100%"})};
 await assertColors();await expect(panel.locator(".quick-tiles .ui-icon")).toHaveCount(4);const darkPath=info.outputPath("quick-panel-dark-rose.png");await panel.screenshot({path:darkPath,animations:"disabled"});await info.attach("quick-panel-dark-rose.png",{path:darkPath,contentType:"image/png"});
 await page.locator("#quickTheme").click();await page.locator("#quickPalette").getByRole("button",{name:"Salvia"}).click();await assertColors();const lightPath=info.outputPath("quick-panel-light-sage.png");await panel.screenshot({path:lightPath,animations:"disabled"});await info.attach("quick-panel-light-sage.png",{path:lightPath,contentType:"image/png"});
 await page.setViewportSize({width:390,height:700});await noOverflow(page);const rect=await panel.boundingBox();expect(rect.x).toBeGreaterThanOrEqual(0);expect(rect.x+rect.width).toBeLessThanOrEqual(391);await page.keyboard.press("Escape");await expect(panel).not.toBeVisible();
});

test("empty library has no default bank and supports creation",async({page})=>{
 await page.evaluate(()=>{localStorage.setItem("sq-collections","[]");localStorage.removeItem("sq-active-bank")});await page.reload();await library(page);await expect(page.locator("#bankCards .bank-card:not(.bank-add)")).toHaveCount(0);await page.locator("#addQuiz").click();await expect(page.locator("#bankEditor")).toBeVisible();await page.locator("#editorClose").click();await noOverflow(page);
});
test("focus mode preserves quiz and restores sidebar",async({page})=>{
 await library(page);await page.locator("#bankCards .bank-card").first().getByRole("button",{name:"Iniciar cuestionario"}).click();const title=await page.locator("#panel .quiz-title").textContent();await page.locator("#quickSettings").click();await page.locator("#quickFocus").click();await expect(page.locator("#appRail")).toBeHidden();await expect(page.locator("#exitFocus")).toBeVisible();await expect(page.locator("#panel .quiz-title")).toHaveText(title);await noOverflow(page);await page.locator("#exitFocus").click();await expect(page.locator("#appRail")).toBeVisible();await expect(page.locator("#panel .quiz-title")).toHaveText(title);
});
test("quick panel accessibility and keyboard dismissal",async({page},info)=>{await library(page);await page.locator("#quickSettings").click();const report=await new AxeBuilder({page}).include("#quickPanel").withTags(["wcag2a","wcag2aa","wcag21aa","wcag2aaa"]).analyze();await info.attach("axe-quick-panel.json",{body:JSON.stringify(report.violations,null,2),contentType:"application/json"});await page.keyboard.press("Escape");await expect(page.locator("#quickSettings")).toBeFocused();await expect(page.locator("#quickPanel")).toBeHidden();expect(report.violations.map(x=>({id:x.id,impact:x.impact}))).toEqual([])});

test("individual study never loads the Supabase SDK or config",async({page})=>{
 const requests=[];page.on("request",r=>requests.push(r.url()));await page.reload();await library(page);await page.locator("#bankCards .bank-card:not(.bank-add)").first().getByRole("button",{name:"Iniciar cuestionario"}).click();await expect(page.locator("#panel .quiz-title")).toBeVisible();expect(requests.filter(u=>u.includes("supabase-js")||u.includes("/api/supabase-config"))).toEqual([]);
});
test("semantic solid contrast reaches AAA across 36 palette combinations",async({page},info)=>{
 const results=await page.evaluate(()=>{const root=document.documentElement;const canvas=document.createElement("canvas");canvas.width=canvas.height=1;const ctx=canvas.getContext("2d",{willReadFrequently:true});const sample=document.createElement("span");sample.hidden=true;document.body.append(sample);const color=name=>{sample.style.color="var(--"+name+")";ctx.fillStyle="#000";ctx.fillStyle=getComputedStyle(sample).color;ctx.fillRect(0,0,1,1);return [...ctx.getImageData(0,0,1,1).data].slice(0,3)};const lum=rgb=>rgb.map(n=>n/255).map(n=>n<=.04045?n/12.92:((n+.055)/1.055)**2.4).reduce((s,n,i)=>s+n*[.2126,.7152,.0722][i],0);const ratio=(a,b)=>{const x=lum(color(a)),y=lum(color(b));return (Math.max(x,y)+.05)/(Math.min(x,y)+.05)};const rows=[];root.classList.remove("high-contrast","decorative");for(const mode of ["light","dark"])for(const palette of ["lavender","rose","sage","blue","peach","mono"])for(const intensity of ["neutral","soft","full"]){root.classList.toggle("dark",mode==="dark");root.dataset.palette=palette;root.dataset.intensity=intensity;for(const [a,b] of [["ink","bg"],["ink","paper"],["ink","soft"],["muted","paper"],["muted","soft"],["accent","paper"],["accent","soft"],["primary-text","accent"],["primary-text","accent-end"],["good","good-bg"],["bad","bad-bg"]])rows.push({mode,palette,intensity,pair:a+"/"+b,ratio:ratio(a,b)})}sample.remove();return rows});await info.attach("semantic-contrast.json",{body:JSON.stringify(results,null,2),contentType:"application/json"});expect(results).toHaveLength(396);expect(results.filter(x=>x.ratio<7)).toEqual([]);
});
test("library and quiz reflow at 320 CSS pixels",async({page})=>{await page.setViewportSize({width:320,height:720});await library(page);await noOverflow(page);await page.locator("#bankCards .bank-card:not(.bank-add)").first().getByRole("button",{name:"Iniciar cuestionario"}).click();await expect(page.locator("#panel .quiz-title")).toBeVisible();await noOverflow(page);await page.locator("#quickSettings").click();await expect(page.locator("#quickPanel")).toBeVisible();await noOverflow(page);await page.keyboard.press("Escape");});

test("focus toggle explains deferred activation and stays open outside study",async({page})=>{
 await library(page);await page.locator("#quickSettings").click();await page.locator("#quickFocus").click();await expect(page.locator("#quickPanel")).toBeVisible();await expect(page.locator("#quickFocus")).toHaveAttribute("aria-pressed","true");await expect(page.locator("#focusStatus")).toContainText("Se aplicará al iniciar");await expect(page.locator("#appRail")).toBeVisible();await page.keyboard.press("Escape");await page.locator("#bankCards .bank-card:not(.bank-add)").first().getByRole("button",{name:"Iniciar cuestionario"}).click();await expect(page.locator("#appRail")).toBeHidden();await page.locator("#exitFocus").click();await expect(page.locator("#appRail")).toBeVisible();
});
test("history deletion is independent of question banks and progress",async({page})=>{
 const rows=[{date:"2026-01-01T12:00:00Z",mode:"study",ids:["test-a"]},{date:"2026-01-02T12:00:00Z",mode:"study",ids:["test-b"]}];await page.evaluate(rows=>{localStorage.setItem("sq-history",JSON.stringify(rows));localStorage.setItem("sq-progress",JSON.stringify({"test-a":{attempts:1,correct:1,favorite:true}}))},rows);await page.reload();await library(page);const before=await page.evaluate(()=>({banks:localStorage.getItem("sq-collections"),progress:localStorage.getItem("sq-progress")}));await page.locator('#appRail [data-destination="history"]').click();await expect(page.getByRole("heading",{name:"Historial de sesiones"})).toBeVisible();page.once("dialog",d=>d.dismiss());await page.getByRole("button",{name:"Borrar historial",exact:true}).click();await expect(page.getByRole("button",{name:"Borrar sesión",exact:true})).toHaveCount(2);page.once("dialog",d=>d.accept());await page.getByRole("button",{name:"Borrar sesión",exact:true}).first().click();await expect(page.getByRole("button",{name:"Borrar sesión",exact:true})).toHaveCount(1);page.once("dialog",d=>d.accept());await page.getByRole("button",{name:"Borrar historial",exact:true}).click();await expect(page.getByText("Todavía no hay sesiones finalizadas.")).toBeVisible();const after=await page.evaluate(()=>({banks:localStorage.getItem("sq-collections"),progress:localStorage.getItem("sq-progress"),history:JSON.parse(localStorage.getItem("sq-history"))}));expect(after.history).toEqual([]);expect(after.banks).toBe(before.banks);expect(after.progress).toBe(before.progress);await page.reload();await page.locator('#appRail [data-destination="history"]').click();await expect(page.getByText("Todavía no hay sesiones finalizadas.")).toBeVisible();
});

test("active question fill follows palette and hover changes inactive background",async({page})=>{
 await library(page);await page.locator("#bankCards .bank-card:not(.bank-add)").first().getByRole("button",{name:"Iniciar cuestionario"}).click();
 const nav=page.locator("#panel .nav"),first=nav.getByRole("button").nth(0),second=nav.getByRole("button").nth(1);
 await expect(first).toHaveAttribute("aria-current","step");
 const colors=async(loc)=>loc.evaluate(e=>{const r=getComputedStyle(document.documentElement),s=getComputedStyle(e),probe=document.createElement("span");document.body.append(probe);const val=k=>{probe.style.color=r.getPropertyValue(k);return getComputedStyle(probe).color};const out={bg:s.backgroundColor,fg:s.color,accent:val("--accent"),on:val("--primary-text"),paper:val("--paper"),soft:val("--soft")};probe.remove();return out});
 await expect.poll(async()=>{const c=await colors(first);return c.bg===c.accent&&c.fg===c.on}).toBe(true);
 await second.hover();await expect.poll(async()=>{const c=await colors(second);return c.bg===c.soft&&c.bg!==c.paper}).toBe(true);
 await second.click();await page.mouse.move(0,0);await expect(second).toHaveAttribute("aria-current","step");await expect(first).not.toHaveAttribute("aria-current","step");
 await expect.poll(async()=>{const c=await colors(first);return c.bg===c.paper}).toBe(true);
 await expect.poll(async()=>{const c=await colors(second);return c.bg===c.accent&&c.fg===c.on}).toBe(true);
});

test("save session settings without starting and restore on reopen",async({page})=>{await library(page);await page.locator("#bankCards .bank-card:not(.bank-add)").first().getByRole("button",{name:"Personalizar sesión"}).click();await page.locator("#shuffle").uncheck();await page.locator("#count").fill("2");await page.locator("#saveSessionOptions").click();await expect(page.locator("#sessionOptionsStatus")).toContainText("Configuración guardada");await expect(page.locator("#panel .quiz-title")).toHaveCount(0);await page.reload();await library(page);await page.locator("#bankCards .bank-card:not(.bank-add)").first().getByRole("button",{name:"Personalizar sesión"}).click();await expect(page.locator("#shuffle")).not.toBeChecked();await expect(page.locator("#count")).toHaveValue("2")});

test("structured question displays title context and task independently",async({page})=>{await page.evaluate(()=>{const banks=JSON.parse(localStorage.getItem("sq-collections"));const q=banks[0].questions[0];q.title="2a. Contador";q.context="Primero.\n\nSegundo.";q.question="Explica el diseño.";q.prompt=[q.title,q.context,q.question].join("\n\n");localStorage.setItem("sq-collections",JSON.stringify(banks))});await page.reload();await library(page);await page.locator("#bankCards .bank-card:not(.bank-add)").first().getByRole("button",{name:"Personalizar sesión"}).click();await page.locator("#shuffle").uncheck();await page.locator("#count").fill("1");await page.locator("#start").click();await expect(page.locator("#panel .quiz-title")).toHaveText("2a. Contador");await expect(page.locator("#panel .question-context").first()).toHaveText("Primero.");await expect(page.locator("#panel .question-context").nth(1)).toHaveText("Segundo.");await expect(page.locator("#panel .question-task")).toHaveText("Explica el diseño.");await noOverflow(page)});
