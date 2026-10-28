import StaffJoin from '@/features/staff/StaffJoin';

export default async function StaffJoinPage({params}:{params:Promise<{locale:string;token:string}>}){const {locale,token}=await params;return <StaffJoin token={token} locale={locale}/>}
