const {test,expect}=require("@playwright/test");
const AxeBuilder=require("@axe-core/playwright").default;
test.beforeEach(async({page})=>{
 await page.route("https://**/*",route=>route.abort());
 await page.addInitScript(()=>{localStorage.setItem("sq-personalization",JSON.stringify({motion:false}));});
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
