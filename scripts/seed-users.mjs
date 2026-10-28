import {createClient} from '@supabase/supabase-js';
const url=process.env.NEXT_PUBLIC_SUPABASE_URL;const key=process.env.SUPABASE_SERVICE_ROLE_KEY;
if(!url||!key)throw new Error('Set NEXT_PUBLIC_SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY');
const supabase=createClient(url,key,{auth:{autoRefreshToken:false,persistSession:false}});
const roles=['owner','manager','waiter','chef','housekeeping','front_desk','accountant'];
for(const role of roles){const email=`${role}@serveflow.local`;const password=process.env.SEED_PASSWORD||'ServeFlow-Demo-2026!';const {data,error}=await supabase.auth.admin.createUser({email,password,email_confirm:true,user_metadata:{full_name:`Demo ${role.replace('_',' ')}`}});if(error&&error.code!=='email_exists')throw error;let id=data.user?.id;if(!id){const {data:users,error:e}=await supabase.auth.admin.listUsers({perPage:1000});if(e)throw e;id=users.users.find(u=>u.email===email)?.id;}if(id){const {error:e}=await supabase.from('profiles').upsert({id,email,full_name:`Demo ${role.replace('_',' ')}`,role,language:'en'});if(e)throw e;}}
console.log('Created demo users. Change passwords before production use.');
