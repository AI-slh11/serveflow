import GuestMenu from '@/features/guest/GuestMenu';
export default async function GuestPage({params}:{params:Promise<{locale:string;token:string}>}){const {locale,token}=await params;return <GuestMenu token={token} locale={locale}/>}
