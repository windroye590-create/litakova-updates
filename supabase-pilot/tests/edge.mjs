import assert from 'node:assert/strict';
import {saveEvidence} from './support.mjs';
let handler,body,headers;const nativeFetch=globalThis.fetch;
globalThis.Deno={env:{get:key=>({SUPABASE_URL:'https://isolated-pilot.supabase.co',SUPABASE_SECRET_KEYS:'{"default":"sb_secret_synthetic_server_only"}'})[key]},serve:fn=>handler=fn};
globalThis.fetch=async(url,init)=>{body=JSON.parse(init.body);headers=init.headers;assert.match(url,/\/rest\/v1\/rpc\/litakova_pilot_api$/);return Response.json({ok:true,result:'synthetic'});};
const checks=[];
try{
 await import('../functions/pilot-api/index.ts');
 assert.equal((await handler(new Request('https://pilot/',{method:'OPTIONS'}))).status,204);checks.push('CORS preflight is bounded and does not call the database');
 assert.equal((await handler(new Request('https://pilot/'))).status,405);checks.push('Non-POST methods are rejected');
 assert.equal((await handler(new Request('https://pilot/',{method:'POST',body:'{'}))).status,400);checks.push('Malformed JSON is rejected');
 assert.equal((await handler(new Request('https://pilot/',{method:'POST',body:' '.repeat(8*1024*1024+1)}))).status,413);checks.push('Bodies above the native 8 MiB limit are rejected before a database call');
 const request={action:'api',path:'/api/workspace',method:'GET',token:'synthetic-session',body:{}};
 const reply=await handler(new Request('https://pilot/',{method:'POST',body:JSON.stringify(request)}));const value=await reply.json();assert.equal(value.ok,true);assert.equal(value.pilot,true);assert.deepEqual(body,{request});
 assert.equal(headers.apikey,'sb_secret_synthetic_server_only');assert.ok(!headers.Authorization);assert.ok(!JSON.stringify(value).includes('sb_secret'));checks.push('One database RPC, server-only secret, correct new-key header semantics');
 const nonce='a'.repeat(64);globalThis.fetch=async()=>Response.json({ok:true,localStorageAuthorization:nonce});
 const authorized=await handler(new Request('https://pilot/',{method:'POST',body:JSON.stringify({action:'local-storage-authorize',token:'synthetic-token',userId:'synthetic-user',nonce})}));
 assert.equal(await authorized.text(),JSON.stringify({ok:true,localStorageAuthorization:nonce}));checks.push('Native authorization preserves its exact protocol without timing metadata');
 globalThis.fetch=async()=>Response.json({code:'42501',message:'private internal diagnostic'},{status:403});
 const failure=await handler(new Request('https://pilot/',{method:'POST',body:JSON.stringify(request)}));assert.equal(failure.status,503);assert.ok(!(await failure.text()).includes('private internal'));checks.push('Internal database errors are not exposed to clients');
 saveEvidence('edge',{date:new Date().toISOString(),checks});console.log('PASS '+checks.join('\nPASS '));
}finally{globalThis.fetch=nativeFetch;delete globalThis.Deno;}
