import {getTranslations} from 'next-intl/server';
import Board from '@/features/board/Board';

export default async function Dashboard({params}:{params:Promise<{locale:string}>}){
 const {locale}=await params;
 const t=await getTranslations();
 return <>
  <head><link rel="manifest" href="/manifest.json"/><meta name="theme-color" content="#173c32"/><meta name="viewport" content="width=device-width, initial-scale=1"/></head>
  <Board locale={locale} messages={{
   app:{name:t('app.name'),subtitle:t('app.subtitle'),today:t('app.today'),search:t('app.search'),signOut:t('app.signOut'),language:t('app.language')},
   nav:{overview:t('nav.overview'),floor:t('nav.floor'),orders:t('nav.orders'),kitchen:t('nav.kitchen'),tasks:t('nav.tasks'),menu:t('nav.menu'),staff:t('nav.staff'),billing:t('nav.billing'),audit:t('nav.audit'),rooms:t('nav.rooms'),bookings:t('nav.bookings'),folio:t('nav.folio'),cash:t('nav.cash'),expenses:t('nav.expenses'),requests:t('nav.requests')},
   dashboard:{title:t('dashboard.goodMorning'),welcome:t('dashboard.welcome'),sales:t('dashboard.sales'),open:t('dashboard.openOrders'),occupied:t('dashboard.occupied'),serve:t('dashboard.avgServe'),pending:t('dashboard.pending'),cash:t('dashboard.cash'),top:t('dashboard.topDishes'),speed:t('dashboard.teamSpeed'),floor:t('dashboard.liveFloor'),view:t('dashboard.viewFloor')},
   floor:{title:t('floor.title'),subtitle:t('floor.subtitle'),all:t('floor.all'),states:{free:t('floor.free'),occupied:t('floor.occupied'),order_pending:t('floor.pending'),food_ready:t('floor.ready'),needs_cleaning:t('floor.clean'),cleaning_in_progress:t('floor.cleaning'),reserved:t('floor.reserved')},section:t('floor.section')},
   orders:{title:t('orders.title'),subtitle:t('orders.subtitle'),table:t('orders.table'),type:t('orders.type'),items:t('orders.items'),total:t('orders.total'),status:t('orders.status'),roomService:t('orders.roomService')},
   kitchen:{title:t('kitchen.title'),subtitle:t('kitchen.subtitle'),preparing:t('kitchen.preparing'),ready:t('kitchen.ready'),elapsed:t('kitchen.elapsed')},
   tasks:{title:t('tasks.title'),subtitle:t('tasks.subtitle'),accept:t('tasks.accept'),done:t('tasks.done'),none:t('tasks.noTasks')},
   menu:{title:t('menu.title'),subtitle:t('menu.subtitle'),available:t('menu.available'),unavailable:t('menu.unavailable')},
   staff:{title:t('staff.title'),subtitle:t('staff.subtitle')},billing:{title:t('billing.title'),subtitle:t('billing.subtitle')},audit:{title:t('audit.title'),subtitle:t('audit.subtitle')},phase2:t.raw('phase2')
  }}/>
 </>;
}
