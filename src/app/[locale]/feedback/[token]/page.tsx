'use client';
import {useState} from 'react';
import {useParams} from 'next/navigation';
import {createClient} from '@/lib/supabase/client';

export default function GuestFeedbackPage(){
 const params=useParams<{locale:string;token:string}>();const [rating,setRating]=useState(5);const [comment,setComment]=useState('');const [done,setDone]=useState(false);const [error,setError]=useState('');
 async function submit(e:React.FormEvent){e.preventDefault();const sb=createClient();if(!sb){setError('Feedback is unavailable.');return}const {error}=await sb.rpc('submit_guest_feedback',{p_token:params.token,p_rating:rating,p_comment:comment||null});if(error)setError(error.message);else setDone(true)}
 return <main className="grid min-h-screen place-items-center bg-cream p-4"><section className="w-full max-w-lg rounded-3xl bg-white p-7 shadow-card"><p className="text-xs font-bold uppercase tracking-widest text-coral">ServeFlow</p><h1 className="mt-3 text-2xl font-extrabold text-forest">How was your visit?</h1>{done?<p className="mt-5 rounded-xl bg-mint p-4 text-sm text-forest">Thank you for sharing your feedback.</p>:<form onSubmit={submit} className="mt-6 grid gap-4"><label className="text-sm font-semibold text-slate-700">Rating <select className="ml-3 rounded-lg border p-2" value={rating} onChange={e=>setRating(Number(e.target.value))}>{[5,4,3,2,1].map(n=><option key={n} value={n}>{n} / 5</option>)}</select></label><label className="text-sm font-semibold text-slate-700">Comments<textarea className="mt-2 min-h-28 w-full rounded-xl border p-3" value={comment} onChange={e=>setComment(e.target.value)} maxLength={2000}/></label>{error&&<p className="text-sm text-red-700">{error}</p>}<button className="h-12 rounded-xl bg-forest font-bold text-white">Send feedback</button></form>}</section></main>
}
