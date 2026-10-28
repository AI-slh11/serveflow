import {randomBytes,createHash} from 'node:crypto';
import {NextResponse} from 'next/server';
import {createClient} from '@supabase/supabase-js';

const roles=['manager','waiter','chef','housekeeping','front_desk','accountant'] as const;

export async function POST(request:Request){
 try{
  const token=request.headers.get('authorization')?.replace(/^Bearer\s+/i,'');
  if(!token)return NextResponse.json({error:'Sign in as an owner or manager first.'},{status:401});
  const url=process.env.NEXT_PUBLIC_SUPABASE_URL,service=process.env.SUPABASE_SERVICE_ROLE_KEY;
  if(!url||!service)return NextResponse.json({error:'Staff invitations are not configured.'},{status:503});
  const admin=createClient(url,service,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data:{user},error:authError}=await admin.auth.getUser(token);
  if(authError||!user)return NextResponse.json({error:'Your session is invalid. Sign in again.'},{status:401});
  const {data:actor}=await admin.from('profiles').select('role,is_active').eq('id',user.id).maybeSingle();
  if(!actor?.is_active||!['owner','manager'].includes(actor.role))return NextResponse.json({error:'Only an active owner or manager can invite staff.'},{status:403});
  const body=await request.json();
  const email=String(body.email||'').trim().toLowerCase();
  const role=String(body.role||'');
  const language=['en','ml','ta'].includes(body.language)?body.language:'en';
  if(!/^\S+@\S+\.\S+$/.test(email)||!roles.includes(role as typeof roles[number]))return NextResponse.json({error:'Enter a valid staff email and role.'},{status:400});
  if(actor.role==='manager'&&role==='manager')return NextResponse.json({error:'Only an owner can invite a manager.'},{status:403});
  const inviteToken=randomBytes(32).toString('base64url');
  const tokenHash=createHash('sha256').update(inviteToken).digest('hex');
  const expiresAt=new Date(Date.now()+7*24*60*60*1000).toISOString();
  const {error:insertError}=await admin.from('staff_invites').insert({token_hash:tokenHash,email,role,language,invited_by:user.id,expires_at:expiresAt});
  if(insertError)return NextResponse.json({error:'Could not create invite. Apply the staff invite migration in Supabase first.'},{status:503});
  const locale=['en','ml','ta'].includes(body.locale)?body.locale:'en';
  const inviteUrl=new URL(`/${locale}/staff/join/${inviteToken}`,request.url).toString();
  await admin.from('audit_log').insert({actor_id:user.id,action:'create_staff_invite',entity_type:'staff_invites',new_data:{email,role,expires_at:expiresAt},created_by:user.id});
  return NextResponse.json({invite:{url:inviteUrl,email,role,expires_at:expiresAt}});
 }catch{return NextResponse.json({error:'Could not create the staff invite.'},{status:500});}
}
