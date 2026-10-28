'use client';
import {useEffect,useMemo,useState} from 'react';
import type React from 'react';

const defaults:any={
  discount_approval_limit:{percent:10,amount:500},
  cancellation_rules:{full_refund_days:7,partial_refund_days:2,partial_refund_percent:50,late_refund_percent:0},
  inventory_alerts:{near_expiry_days:7,price_change_percent:10},
};
type Entry={key:string;value:any;description:string};
type Props={settings:Entry[];busy:boolean;onSave:(entries:Entry[])=>Promise<boolean>};

export default function RestaurantSettings({settings,busy,onSave}:Props){
  const values=useMemo(()=>Object.fromEntries((settings||[]).map(x=>[x.key,x.value])),[settings]);
  const [discount,setDiscount]=useState(defaults.discount_approval_limit);
  const [cancel,setCancel]=useState(defaults.cancellation_rules);
  const [inventory,setInventory]=useState(defaults.inventory_alerts);
  const [gstin,setGstin]=useState('');
  useEffect(()=>{
    setDiscount({...defaults.discount_approval_limit,...(values.discount_approval_limit||{})});
    setCancel({...defaults.cancellation_rules,...(values.cancellation_rules||{})});
    setInventory({...defaults.inventory_alerts,...(values.inventory_alerts||{})});
    setGstin(String(values.gstin?.value||''));
  },[values]);
  const field=(label:string,value:any,onChange:(v:string)=>void,max=100000)=><label className="block text-xs font-bold text-slate-600">{label}<input type="number" min="0" max={max} step="0.01" value={value} onChange={e=>onChange(e.target.value)} className="mt-1.5 h-11 w-full rounded-xl border border-slate-200 px-3 text-sm font-medium"/></label>;
  async function submit(e:React.FormEvent){
    e.preventDefault();
    const n=(v:string)=>Number(v);
    await onSave([
      {key:'discount_approval_limit',value:{percent:n(discount.percent),amount:n(discount.amount)},description:'Manager approval thresholds for bill discounts'},
      {key:'cancellation_rules',value:{full_refund_days:n(cancel.full_refund_days),partial_refund_days:n(cancel.partial_refund_days),partial_refund_percent:n(cancel.partial_refund_percent),late_refund_percent:n(cancel.late_refund_percent)},description:'Booking cancellation refund rules'},
      {key:'inventory_alerts',value:{near_expiry_days:n(inventory.near_expiry_days),price_change_percent:n(inventory.price_change_percent)},description:'Inventory expiry and price-change alerts'},
      {key:'gstin',value:{value:gstin.trim()},description:'GST registration number for invoices'},
    ]);
  }
  return <><header className="mb-6"><h1 className="text-2xl font-extrabold text-forest">Restaurant settings</h1><p className="mt-1 text-sm text-slate-500">Change routine billing, cancellation and stock-alert rules from the website. Changes are audit logged.</p></header>
    <form onSubmit={submit} className="space-y-4">
      <section className="rounded-2xl border border-slate-100 bg-white p-5 shadow-card"><h2 className="font-extrabold text-forest">Billing and GST</h2><p className="mt-1 text-xs text-slate-500">GST registration and manager discount approval limits.</p><label className="mt-4 block text-xs font-bold text-slate-600">GSTIN<input maxLength={15} value={gstin} onChange={e=>setGstin(e.target.value.toUpperCase())} placeholder="Optional GSTIN" className="mt-1.5 h-11 w-full rounded-xl border border-slate-200 px-3 text-sm sm:max-w-md"/></label><div className="mt-4 grid gap-3 sm:grid-cols-2">{field('Discount percent before owner approval',discount.percent,v=>setDiscount({...discount,percent:v}),100)}{field('Discount amount before owner approval (INR)',discount.amount,v=>setDiscount({...discount,amount:v}),10000000)}</div></section>
      <section className="rounded-2xl border border-slate-100 bg-white p-5 shadow-card"><h2 className="font-extrabold text-forest">Cancellation refunds</h2><p className="mt-1 text-xs text-slate-500">Refund percentages apply to booking advances.</p><div className="mt-4 grid gap-3 sm:grid-cols-2">{field('Days before check-in for full refund',cancel.full_refund_days,v=>setCancel({...cancel,full_refund_days:v}),365)}{field('Days before check-in for partial refund',cancel.partial_refund_days,v=>setCancel({...cancel,partial_refund_days:v}),365)}{field('Partial refund (%)',cancel.partial_refund_percent,v=>setCancel({...cancel,partial_refund_percent:v}),100)}{field('Late cancellation refund (%)',cancel.late_refund_percent,v=>setCancel({...cancel,late_refund_percent:v}),100)}</div></section>
      <section className="rounded-2xl border border-slate-100 bg-white p-5 shadow-card"><h2 className="font-extrabold text-forest">Inventory alerts</h2><p className="mt-1 text-xs text-slate-500">Choose the near-expiry window and supplier price-change threshold.</p><div className="mt-4 grid gap-3 sm:grid-cols-2">{field('Near-expiry window (days)',inventory.near_expiry_days,v=>setInventory({...inventory,near_expiry_days:v}),365)}{field('Price change alert threshold (%)',inventory.price_change_percent,v=>setInventory({...inventory,price_change_percent:v}),1000)}</div></section>
      <div className="flex justify-end"><button disabled={busy} className="min-h-11 rounded-xl bg-forest px-5 text-sm font-bold text-white disabled:opacity-50">{busy?'Saving…':'Save settings'}</button></div>
    </form>
    <aside className="mt-5 rounded-xl border border-amber-200 bg-amber-50 p-4 text-xs leading-5 text-amber-900"><b>Provider setup and account security:</b> hosting, database project creation, API secrets, domains, provider billing and account recovery remain in Vercel/Supabase. Never put service-role keys or provider passwords in restaurant settings. Staff can use ServeFlow for daily operations without opening those dashboards.</aside>
  </>;
}
