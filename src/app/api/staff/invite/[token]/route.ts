import {createHash} from 'node:crypto';
import {NextResponse} from 'next/server';
import {createClient} from '@supabase/supabase-js';

export async function GET(_request:Request,{params}:{params:Promise<{token:string}>}){
 try{
  const {token}=await params;
  const url=process.env.NEXT_PUBLIC_SUPABASE_URL,service=process.env.SUPABASE_SERVICE_ROLE_KEY;
  if(!url||!service)return NextResponse.json({error:'Invitations are not configured.'},{status:503});
  if(!/^[A-Za-z0-9_-]{40,50}$/.test(token))return NextResponse.json({error:'This invite link is invalid.'},{status:404});
  const hash=createHash('sha256').update(token).digest('hex');
  const admin=createClient(url,service,{auth:{autoRefreshToken:false,persistSession:false}});
  const {data,error}=await admin.from('staff_invites').select('email,role,language,expires_at,used_at').eq('token_hash',hash).maybeSingle();
  if(error||!data||data.used_at||new Date(data.expires_at).getTime()<=Date.now())return NextResponse.json({error:'This invite is invalid, expired, or already used. Ask the owner for a new link.'},{status:404});
  return NextResponse.json({invite:{email:data.email,role:data.role,language:data.language,expires_at:data.expires_at}});
 }catch{return NextResponse.json({error:'Could not check this invite.'},{status:500});}
}
