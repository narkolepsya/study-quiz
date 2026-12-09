module.exports = function handler(req,res) {
  res.setHeader("Cache-Control","public, max-age=60, s-maxage=300");
  if(req.method!=="GET") return res.status(405).json({error:"Method not allowed"});
  const url=process.env.SUPABASE_URL;
  const key=process.env.SUPABASE_PUBLISHABLE_KEY;
  if(!url||!key||!key.startsWith("sb_publishable_")) {res.setHeader("Cache-Control","no-store");return res.status(503).json({error:"Supabase no configurado"});}
  return res.status(200).json({url,key});
};