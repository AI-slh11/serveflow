import GuestMenu from '@/features/guest/GuestMenu';
export default function GuestPage({params}:{params:{locale:string;token:string}}){return <GuestMenu token={params.token} locale={params.locale}/>}
