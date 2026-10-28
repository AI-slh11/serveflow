import {NextResponse} from 'next/server';
import {createClient} from '@supabase/supabase-js';

const roles=['owner','manager','waiter','chef','housekeeping','front_desk','accountant'] as const;
type Context={params:{id:string}};

async function authorize(request:Request){
 const token=request.headers.get('authorization')?.replace(/^Bearer\s+/i,'');
 if(!token)throw new Error('401|Authentication required.');
 const url=process.env.NEXT_PUBLIC_SUPABASE_URL,service=process.env.SUPABASE_SERVICE_ROLE_KEY;
 if(!url||!service)throw new Error('503|Staff account editing is not configured.');
 const admin=createClient(url,service,{auth:{autoRefreshToken:false,persistSession:false}});
 const {data:{user},error}=await admin.auth.getUser(token);
 if(error||!user)throw new Error('401|Your session is invalid. Sign in again.');
 const {data:actor}=await admin.from('profiles').select('role,is_active').eq('id',user.id).maybeSingle();
 if(!actor?.is_active||!['owner','manager'].includes(actor.role))throw new Error('403|Only an active owner or manager can manage staff.');
 return {admin,user,actor};
}
function authError(error:unknown){const message=error instanceof Error?error.message:'Request failed.';const [status,...rest]=message.split('|');return NextResponse.json({error:rest.join('|')||message},{status:Number(status)||500})}

export async function GET(request:Request,{params}:Context){
 try{
  const {admin}=await authorize(request);
  const {data:profile,error}=await admin.from('profiles').select('id,email,full_name,role,language,is_active').eq('id',params.id).maybeSingle();
  if(error||!profile)return NextResponse.json({error:'Staff profile not found.'},{status:404});
  const {data:{user},error:authError}=await admin.auth.admin.getUserById(params.id);
  if(authError||!user)return NextResponse.json({error:'Could not load the sign-in email.'},{status:502});
  if(profile.role==='owner'&&user.id!==profile.id)return NextResponse.json({error:'Not authorized.'},{status:403});
  return NextResponse.json({staff:{...profile,email:user.email||profile.email||''}});
 }catch(error){return authError(error)}
}

export async function PATCH(request:Request,{params}:Context){
 try{
  const {admin,user:actorUser,actor}=await authorize(request);
  const {data:current,error:readError}=await admin.from('profiles').select('id,email,full_name,role,language,is_active').eq('id',params.id).maybeSingle();
  if(readError||!current)return NextResponse.json({error:'Staff profile not found.'},{status:404});
  if(current.role==='owner'&&current.id!==actorUser.id)return NextResponse.json({error:'Only an owner may edit their own owner profile.'},{status:403});
  if(current.role==='manager'&&actor.role!=='owner'&&current.id!==actorUser.id)return NextResponse.json({error:'Only an owner can edit a manager profile.'},{status:403});
  const body=await request.json();
  const email=body.email===undefined?undefined:String(body.email).trim().toLowerCase();
  const fullName=body.full_name===undefined?undefined:String(body.full_name).trim();
  const password=body.password===undefined?'':String(body.password);
  const nextRole=body.role===undefined?current.role:String(body.role);
  const language=body.language===undefined?current.language:String(body.language);
  const isActive=body.is_active===undefined?current.is_active:Boolean(body.is_active);
  if(email!==undefined&&!/^\S+@\S+\.\S+$/.test(email))return NextResponse.json({error:'Enter a valid email address.'},{status:400});
  if(fullName!==undefined&&(!fullName||fullName.length>120))return NextResponse.json({error:'Name is required and must be 120 characters or fewer.'},{status:400});
  if(password&&(password.length<10||password.length>128))return NextResponse.json({error:'A new password must be between 10 and 128 characters.'},{status:400});
  if(!roles.includes(nextRole as typeof roles[number]))return NextResponse.json({error:'Choose a valid staff role.'},{status:400});
  if(!['en','ml','ta'].includes(language))return NextResponse.json({error:'Choose English, Malayalam, or Tamil.'},{status:400});
  if(current.role==='owner'&&nextRole!=='owner')return NextResponse.json({error:'An owner account cannot be changed to a staff role here.'},{status:400});
  if(current.role!=='owner'&&nextRole==='owner')return NextResponse.json({error:'An owner cannot be assigned from staff editing.'},{status:400});
  if(actor.role==='manager'&&(current.role==='manager'||nextRole==='manager'))return NextResponse.json({error:'Only an owner can manage manager accounts.'},{status:403});
  if(params.id===actorUser.id&&!isActive)return NextResponse.json({error:'You cannot deactivate your own account.'},{status:400});
  const {data:{user:authUser},error:authReadError}=await admin.auth.admin.getUserById(params.id);
  if(authReadError||!authUser)return NextResponse.json({error:'Could not load the staff login.'},{status:502});
  const oldEmail=authUser.email||current.email||'';
  const newEmail=email??oldEmail;
  const profileUpdate={full_name:fullName??current.full_name,email:newEmail,role:nextRole,language,is_active:isActive};
  const {error:profileError}=await admin.from('profiles').update(profileUpdate).eq('id',params.id);
  if(profileError)return NextResponse.json({error:profileError.message},{status:400});
  const authUpdate:any={};
  if(email!==undefined&&newEmail!==oldEmail){authUpdate.email=newEmail;authUpdate.email_confirm=true;}
  if(password)authUpdate.password=password;
  if(Object.keys(authUpdate).length){
   const {error:updateError}=await admin.auth.admin.updateUserById(params.id,authUpdate);
   if(updateError){await admin.from('profiles').update({full_name:current.full_name,email:current.email||oldEmail,role:current.role,language:current.language,is_active:current.is_active}).eq('id',params.id);return NextResponse.json({error:updateError.message},{status:400});}
  }
  await admin.from('audit_log').insert({actor_id:actorUser.id,action:'update_staff_profile',entity_type:'profiles',entity_id:params.id,old_data:{full_name:current.full_name,email:oldEmail,role:current.role,language:current.language,is_active:current.is_active},new_data:{full_name:profileUpdate.full_name,email:newEmail,role:nextRole,language,is_active:isActive,password_changed:!!password},created_by:actorUser.id});
  return NextResponse.json({staff:{...profileUpdate,id:params.id}});
 }catch(error){return authError(error)}
}
