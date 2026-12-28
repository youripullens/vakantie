const origins = new Set(["https://optijonko.nl","https://www.optijonko.nl","https://youripullens.nl","https://www.youripullens.nl","https://youripullens.github.io"]);
const encoder = new TextEncoder();
const maxBody = 4096;
async function clientHash(req: Request, key: string): Promise<string> {
 const ip = (req.headers.get("cf-connecting-ip") || req.headers.get("x-forwarded-for")?.split(",")[0] || "unknown").trim().slice(0,128);
 const hmac = await crypto.subtle.importKey("raw",encoder.encode(key),{name:"HMAC",hash:"SHA-256"},false,["sign"]);
 const day = new Date().toISOString().slice(0,10);
 const bytes = await crypto.subtle.sign("HMAC",hmac,encoder.encode("vakantie-rate-limit:"+day+":"+ip));
 return Array.from(new Uint8Array(bytes),b=>b.toString(16).padStart(2,"0")).join("");
}
async function smallBody(req: Request): Promise<string|null> {
 const length = req.headers.get("content-length");
 if(length && Number(length)>maxBody) return null;
 if(!req.body) return "";
 const reader = req.body.getReader();
 const decoder = new TextDecoder();
 let total=0,raw="";
 try {
  for (;;) {
   const {done,value}=await reader.read();
   if(done) break;
   total+=value.byteLength;
   if(total>maxBody){await reader.cancel();return null;}
   raw+=decoder.decode(value,{stream:true});
  }
  return raw+decoder.decode();
 } finally {reader.releaseLock();}
}
Deno.serve(async (req: Request) => {
 const origin=req.headers.get("origin")||"";
 const headers: Record<string,string>={"Content-Type":"application/json","Cache-Control":"no-store","Vary":"Origin","X-Content-Type-Options":"nosniff","Access-Control-Allow-Methods":"POST, OPTIONS","Access-Control-Allow-Headers":"content-type","Access-Control-Expose-Headers":"Retry-After"};
 if(origins.has(origin)) headers["Access-Control-Allow-Origin"]=origin;
 const reply=(data:unknown,status=200,extra:Record<string,string>={})=>new Response(JSON.stringify(data),{status,headers:{...headers,...extra}});
 if(origin&&!origins.has(origin)) return reply({error:"Niet toegestaan"},403);
 if(req.method==="OPTIONS") return new Response(null,{status:204,headers});
 if(req.method!=="POST") return reply({error:"Alleen POST"},405);
 const url=Deno.env.get("SUPABASE_URL")!;
 const key=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
 const rpcHeaders={"Content-Type":"application/json","apikey":key,"Authorization":"Bearer "+key};
 try {
  const limited=await fetch(url+"/rest/v1/rpc/vakantie_rate_limit",{method:"POST",headers:rpcHeaders,body:JSON.stringify({p_client:await clientHash(req,key)}),signal:AbortSignal.timeout(8000)});
  if(!limited.ok) return reply({error:"Stemservice tijdelijk niet bereikbaar. Probeer zo opnieuw."},503);
  const allowed=await limited.json();
  if(allowed!==true) return reply({error:"Te veel verzoeken. Wacht even en probeer opnieuw."},429,{"Retry-After":String(60-new Date().getUTCSeconds())});
 } catch {return reply({error:"Stemservice tijdelijk niet bereikbaar. Probeer zo opnieuw."},503);}
 try {
  if(!(req.headers.get("content-type")||"").toLowerCase().startsWith("application/json")) return reply({error:"Ongeldig verzoek"},415);
  const raw=await smallBody(req);
  if(raw===null) return reply({error:"Verzoek te groot"},413);
  const data=JSON.parse(raw);
  if(!data||typeof data!=="object"||Array.isArray(data)) return reply({error:"Ongeldig verzoek"},400);
  const action=data.action;
  if(!["progress","load","save","admin","close","open"].includes(action)) return reply({error:"Ongeldige actie"},400);
  if(action!=="progress" && (typeof data.token!=="string"||! /^[a-f0-9]{64}$/.test(data.token))) return reply({error:"Ongeldige stemcode"},401);
  if(action==="save" && (!Array.isArray(data.order)||data.order.length!==3||new Set(data.order).size!==3||data.order.some((x:unknown)=>typeof x!=="string"||x.length>80))) return reply({error:"Kies alle drie opties"},400);
  if(data.name!=null&&(typeof data.name!=="string"||data.name.length>40))return reply({error:"Naam maximaal 40 tekens"},400);
  const res=await fetch(url+"/rest/v1/rpc/vakantie_vote_api",{method:"POST",headers:rpcHeaders,body:JSON.stringify({p_action:action,p_token:action==="progress"?null:data.token,p_order:action==="save"?data.order:null,p_name:action==="save"?data.name??null:null}),signal:AbortSignal.timeout(8000)});
  const payload=await res.json();
  if(!res.ok){
   if(payload.code==="28000")return reply({error:"Ongeldige persoonlijke code"},401);
   if(payload.code==="22023")return reply({error:payload.message},400);
   return reply({error:"Database tijdelijk niet bereikbaar"},502);
  }
  return reply(payload);
 } catch {return reply({error:"Verzoek kon niet worden verwerkt"},400);}
});