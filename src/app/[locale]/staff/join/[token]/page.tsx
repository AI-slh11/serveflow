import StaffJoin from '@/features/staff/StaffJoin';

export default function StaffJoinPage({params}:{params:{locale:string;token:string}}){return <StaffJoin token={params.token} locale={params.locale}/>}
