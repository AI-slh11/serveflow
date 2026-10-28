import StayRequest from '@/features/guest/StayRequest';
export default async function StayPage({params}:{params:Promise<{locale:string}>}){const {locale}=await params;return <StayRequest locale={locale}/>}
