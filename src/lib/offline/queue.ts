import Dexie,{type Table} from 'dexie';
export type QueuedAction={id?:number;kind:string;payload:Record<string,unknown>;createdAt:string;attempts:number};
class ServeFlowDB extends Dexie{actions!:Table<QueuedAction,number>;constructor(){super('serveflow-offline');this.version(1).stores({actions:'++id,kind,createdAt'});}}
export const offlineDB=typeof window!=='undefined'?new ServeFlowDB():null;
export async function queueAction(kind:string,payload:Record<string,unknown>){if(!offlineDB)return;await offlineDB.actions.add({kind,payload,createdAt:new Date().toISOString(),attempts:0});}
export async function syncQueue(run:(kind:string,payload:Record<string,unknown>,createdAt:string)=>Promise<boolean>){if(!offlineDB)return;const pending=await offlineDB.actions.orderBy('id').toArray();for(const item of pending){try{if(await run(item.kind,item.payload,item.createdAt)&&item.id!==undefined)await offlineDB.actions.delete(item.id);else if(item.id!==undefined)await offlineDB.actions.update(item.id,{attempts:item.attempts+1})}catch{if(item.id!==undefined)await offlineDB.actions.update(item.id,{attempts:item.attempts+1})}}}
