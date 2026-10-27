import '../globals.css';
import {NextIntlClientProvider} from 'next-intl';
import {getMessages,setRequestLocale} from 'next-intl/server';
import {notFound} from 'next/navigation';
export function generateStaticParams(){return ['en','ml','ta'].map(locale=>({locale}));}
export default async function LocaleLayout({children,params}:{children:React.ReactNode;params:{locale:string}}){if(!['en','ml','ta'].includes(params.locale))notFound();setRequestLocale(params.locale);const messages=await getMessages();return <html lang={params.locale}><body><NextIntlClientProvider messages={messages}>{children}</NextIntlClientProvider></body></html>}
