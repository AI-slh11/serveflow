import {createHash} from 'node:crypto';
import {NextResponse} from 'next/server';
import {createClient} from '@supabase/supabase-js';

export async function POST(request:Request){
 let admin:any=null;
 let createdUserId:string|null=null;
 try{
  const body=await request.json();
  const token=String(body.token||'');
  const email=String(body.email||'').trim().toLowerCase();
  const fullName=String(body.full_name||'').trim();
  const password=String(body.password||'');
  const language=['en','ml','ta'].includes(body.language)?body.language:'en';
  if(!/^[A-Za-z0-9_-]{40,50}$/.test(token)||!/^\S+@\S+\.\S+$/.test(email)||!fullName||fullName.length>120||password.length<10||password.length>128)return NextResponse.json({error:'Enter your invited email, full name, and a password of at least 10 characters.'},{status:400});
  const url=process.env.NEXT_PUBLIC_SUPABASE_URL,service=process.env.SUPABASE_SERVICE_ROLE_KEY;
  if(!url||!service)return NextResponse.json({error:'Staff sign-up is not configured.'},{status:503});
  admin=createClient(url,service,{auth:{autoRefreshToken:false,persistSession:false}});
  const tokenHash=createHash('sha256').update(token).digest('hex');
  const {data:invite,error:inviteError}=await admin.from('staff_invites').select('email,role,language,expires_at,used_at').eq('token_hash',tokenHash).maybeSingle();
  if(inviteError||!invite||invite.used_at||new Date(invite.expires_at).getTime()<=Date.now())return NextResponse.json({error:'This invite is invalid, expired, or already used. Ask the owner for a new link.'},{status:410});
  if(invite.email.toLowerCase()!==email)return NextResponse.json({error:'Use the email address the owner invited.'},{status:400});
  const {data:created,error:createError}=await admin.auth.admin.createUser({email,password,email_confirm:true,user_metadata:{full_name:fullName}});
  if(createError||!created.user)return NextResponse.json({error:createError?.message||'Could not create your login.'},{status:400});
  createdUserId=created.user.id;
  const {error:profileError}=await admin.from('profiles').insert({id:created.user.id,email,full_name:fullName,role:invite.role,language:invite.language||language,is_active:true,created_by:null});
  if(profileError){await admin.auth.admin.deleteUser(created.user.id);return NextResponse.json({error:'Could not create your staff profile. Ask the owner to create a fresh invite.'},{status:500});}
  const {data:claimed,error:claimError}=await admin.rpc('consume_staff_invite',{p_token_hash:tokenHash,p_email:email});
  if(claimError||!claimed?.length){await admin.from('profiles').delete().eq('id',created.user.id);await admin.auth.admin.deleteUser(created.user.id);return NextResponse.json({error:'This invite has already been used or expired. Ask the owner for a new link.'},{status:409});}
  createdUserId=null;
  await admin.from('audit_log').insert({actor_id:created.user.id,action:'accept_staff_invite',entity_type:'profiles',entity_id:created.user.id,new_data:{email,role:invite.role}});
  return NextResponse.json({created:true,role:invite.role});
 }catch{
  if(admin&&createdUserId)await admin.auth.admin.deleteUser(createdUserId);
  return NextResponse.json({error:'Could not complete staff registration.'},{status:500});
 }
}
