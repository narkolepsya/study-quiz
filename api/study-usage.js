const crypto=require("node:crypto");
const hash=s=>crypto.createHash("sha256").update(s).digest();
module.exports=async(req,res)=>{
 res.setHeader("Cache-Control","no-store");
 if(req.method!=="POST")return res.status(405).json({error:"Método no permitido."});
 const {STUDY_ADMIN_CODE:code,SUPABASE_URL:url,SUPABASE_SERVICE_ROLE_KEY:service}=process.env;
 if(!code||code.length<20||!url||!service)return res.status(503).json({error:"Panel de administración no configurado."});
 const supplied=req.headers["x-study-admin"];
 if(typeof supplied!=="string"||supplied.length>256||!crypto.timingSafeEqual(hash(supplied),hash(code)))return res.status(403).json({error:"Acceso denegado."});
 try{const r=await fetch(url+"/rest/v1/rpc/study_usage_snapshot",{method:"POST",headers:{apikey:service,Authorization:"Bearer "+service,"Content-Type":"application/json"},body:"{}",signal:AbortSignal.timeout(8000)});if(!r.ok)return res.status(502).json({error:"No se pudo consultar el consumo."});return res.status(200).json(await r.json())}catch{return res.status(502).json({error:"Error de conexión."})}
};