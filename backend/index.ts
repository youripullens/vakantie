const origins = new Set(["https://youripullens.nl","https://www.youripullens.nl","https://youripullens.github.io"]);
Deno.serve(async (req: Request) => {
 const origin=req.headers.get("origin")||"";
 const headers: Record<string,string>={"Content-Type":"application/json","Cache-Control":"no-store","Vary":"Origin","Access-Control-Allow-Methods":"POST, OPTIONS","Access-Control-Allow-Headers":"content-type, apikey, authorization"};
 if(origins.has(origin)) headers["Access-Control-Allow-Origin"]=origin;
 const reply=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers});
 if(origin&&!origins.has(origin)) return reply({error:"Niet toegestaan"},403);
 if(req.method==="OPTIONS") return new Response(null,{status:204,headers});
 if(req.method!=="POST") return reply({error:"Alleen POST"},405);
 try {
 const raw=await req.text(); if(raw.length>4096) return reply({error:"Verzoek te groot"},413);
 const data=JSON.parse(raw);
 const action=data.action;
 if(!["progress","load","save","admin","close","open"].includes(action)) return reply({error:"Ongeldige actie"},400);
 if(action!=="progress" && (typeof data.token!=="string"||! /^[a-f0-9]{64}$/.test(data.token))) return reply({error:"Ongeldige stemcode"},401);
 if(action==="save" && (!Array.isArray(data.order)||data.order.length!==3||new Set(data.order).size!==3||data.order.some((x:unknown)=>typeof x!=="string"))) return reply({error:"Kies alle drie opties"},400);
 if(data.name!=null&&(typeof data.name!=="string"||data.name.length>40))return reply({error:"Naam maximaal 40 tekens"},400);
 const url=Deno.env.get("SUPABASE_URL")!;
 const key=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
 const res=await fetch(url+"/rest/v1/rpc/vakantie_vote_api",{method:"POST",headers:{"Content-Type":"application/json","apikey":key,"Authorization":"Bearer "+key},body:JSON.stringify({p_action:action,p_token:data.token??null,p_order:action==="save"?data.order:null,p_name:action==="save"?data.name??null:null})});
 const payload=await res.json();
 if(!res.ok) {
  if(payload.code==="28000")return reply({error:"Ongeldige persoonlijke code"},401);
  if(payload.code==="22023")return reply({error:payload.message},400);
  return reply({error:"Database tijdelijk niet bereikbaar"},502);
 }
 return reply(payload);
 } catch {return reply({error:"Verzoek kon niet worden verwerkt"},400);}
});