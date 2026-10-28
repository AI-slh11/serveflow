import {NextResponse} from 'next/server';
import {createClient} from '@supabase/supabase-js';

const roles=['manager','waiter','chef','housekeeping','front_desk','accountant'] as const;

export async function POST(request:Request){
 try{
  const token=request.headers.get('authorization')?.replace(/^Bearer\s+/i,'');
  if(!token)return NextResponse.json({error:'Sign in as an owner or manager first.'},{status:401});
  const url=process.env.NEXT_PUBLIC_SUPABASE_URL;
  const service=process.env.SUPABASE_SERVICE_ROLE_KEY;
  if(!url||!service)return NextResponse.json({error:'Staff account creation is not configured. Add SUPABASE_SERVICE_ROLE_KEY to Vercel server environment variables, then redeploy.'},{status:503});
  const admin=createClient(url,service,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data:{user},error:authError}=await admin.auth.getUser(token);
  if(authError||!user)return NextResponse.json({error:'Your session is invalid. Sign in again.'},{status:401});
  const {data:actor}=await admin.from('profiles').select('role,is_active').eq('id',user.id).maybeSingle();
  if(!actor?.is_active||!['owner','manager'].includes(actor.role))return NextResponse.json({error:'Only an active owner or manager can add staff.'},{status:403});
  const body=await request.json();
  const email=String(body.email||'').trim().toLowerCase();
  const fullName=String(body.full_name||'').trim();
  const password=String(body.password||'');
  const role=String(body.role||'');
  const language=['en','ml','ta'].includes(body.language)?body.language:'en';
  if(!/^\S+@\S+\.\S+$/.test(email)||!fullName||fullName.length>120||password.length<10||password.length>128||!roles.includes(role as typeof roles[number]))return NextResponse.json({error:'Enter a valid email, name, role, and a password between 10 and 128 characters.'},{status:400});
  if(actor.role==='manager'&&role==='manager')return NextResponse.json({error:'Only an owner can create a manager account.'},{status:403});
  const {data:created,error:createError}=await admin.auth.admin.createUser({email,password,email_confirm:true,user_metadata:{full_name:fullName}});
  if(createError||!created.user)return NextResponse.json({error:createError?.message||'Could not create the account.'},{status:400});
  const {error:profileError}=await admin.from('profiles').insert({id:created.user.id,email,full_name:fullName,role,language,is_active:true,created_by:user.id});
  if(profileError){await admin.auth.admin.deleteUser(created.user.id);return NextResponse.json({error:`Account setup failed: ${profileError.message}`},{status:500});}
  await admin.from('audit_log').insert({actor_id:user.id,action:'create_staff_account',entity_type:'profiles',entity_id:created.user.id,new_data:{email,full_name:fullName,role},created_by:user.id});
  return NextResponse.json({staff:{id:created.user.id,email,full_name:fullName,role,language,is_active:true}});
 }catch{return NextResponse.json({error:'Could not create the staff account.'},{status:500});}
}
