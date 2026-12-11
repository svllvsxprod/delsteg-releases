// Synthetic protocol examples for the public Windows installer check, behind loopback sign-in.
module.exports = function createFixture(mark) {
  const boxes = [
    {id:'studio', label:'Studio desk', address:'studio@example.invalid', owned:true, access:'owner', sharing:'private'},
    {id:'review', label:'Review desk', address:'review@example.invalid', owned:false, access:'read', sharing:'read'},
    {id:'offline', label:'Unavailable desk', address:'offline@example.invalid', owned:true, access:'owner', sharing:'private'}
  ];
  const sample = (accountId, subject) => ({id:'17', accountId, accountLabel:boxes.find(b=>b.id===accountId).label,
    subject, from:'author@example.invalid', to:boxes.find(b=>b.id===accountId).address, date:'2026-01-20T09:00:00Z', unread:true, snippet:'Sample note'});
  const owner = sample('studio','Personal review'), shared = sample('review','Team review');
  const firstMessage = {id:'fixture1',sender:'Peer',text:'A sample from the team',taskId:'orbit-42',createdAt:'2026-01-20T09:00:00Z'};
  const messages=[firstMessage];
  const [major,minor,patch]=(process.env.SESSION_TAG || '').slice(1).split('.').map(Number);
  const richChat=major>0 || minor>1 || (minor===1 && patch>=20);
  let conversationVersion=1;
  let rejectedRequestId=null;
  const capabilities={richMessages:true};
  const peerUpdate={...firstMessage,id:'peer-update',taskId:null,text:'Original peer note',revision:1,
    format:'plain',attachments:[],createdAt:'2026-01-20T08:59:00Z'};
  if(richChat){
    Object.assign(firstMessage,{revision:1,format:'plain',attachments:[]});
    messages.unshift(peerUpdate);
  }
  // Both chat reads see the same peer-side change, including polls before manual refresh.
  function chatState(){
    if(!richChat)return {};
    const fs=require('node:fs');
    if(messages.includes(peerUpdate)){
      if(peerUpdate.revision===1 && fs.existsSync('comms-peer-edit')){
        peerUpdate.text='Revised peer note';
        peerUpdate.revision++;
        conversationVersion++;
      }
      if(fs.existsSync('comms-peer-delete')){
        messages.splice(messages.indexOf(peerUpdate),1);
        conversationVersion++;
      }
    }
    return {capabilities,conversationVersion};
  }
  const files=new Map();
  let nextFile=1;
  function parseAttachments(items,current=[]){
    if(!Array.isArray(items) || items.length!==1)return null;
    const item=items[0];
    if(!item)return null;
    if(item.id)return current.some(file=>file.id===item.id)?current:null;
    if(item.mime!=='image/png' || typeof item.name!=='string' || !item.name || typeof item.data!=='string')return null;
    const data=Buffer.from(item.data.replace(/^data:image\/png;base64,/,''),'base64');
    if(!data.subarray(0,8).equals(Buffer.from('89504e470d0a1a0a','hex')))return null;
    const id='png-'+nextFile++;
    files.set(id,data);
    return [{id,name:item.name,mime:item.mime,size:data.length}];
  }
  const note={id:'qa-note',revision:1,title:'Window sample note',type:'text',body:'Initial sample'};
  const sampleServer={id:'demo-host',title:'Example host',revision:3,provider:'Example provider',description:'Synthetic host',
    addresses:['host.example.invalid'],deployments:[{projectId:'orbit',role:'initial-role',address:'orbit.example.invalid'}]};
  const assigned={id:'orbit-42',number:42,projectId:'orbit',title:'Paint the moon',status:'doing',assignees:['Sample','Peer']};
  let sent=false, draft=false;
  const uuid = value => typeof value==='string' && /^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(value);
  return async function serve(req,send) {
    const url=new URL(req.url,'https://localhost');
    if(!/^\/api\/(mail|chat)(\/|$)/.test(url.pathname)&&!['/api/projects/orbit/preview','/api/workspace','/api/notes/qa-note','/api/servers/demo-host','/api/tasks/orbit-42/attachments/gallery'].includes(url.pathname))return false;
    const reply=(value,status=200)=>{send(value,status);return true;};
    const body=async()=>{let text='';for await(const part of req)text+=part;return JSON.parse(text);};
    const key=req.method+' '+url.pathname;
    const image=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAALQAAABYCAIAAADTKUqcAAABz0lEQVR4nO3dwUkDQRTH4U1IAZYgePakZViEDdmD9YglePDsyRK8iAjJP0LYmX0zft9RREbeb1/WhJjdzd3DAqfsT34VxME54iASB5E4iMRBJA4icRCJg0gcROIgEgeROIgOSw2vz9fnv+H+8b3XWfi22/Yl+z+bOKaSyeO4oIljKpktjlWy+E0ik9yQrl5Go59J7zjaTVEfAz+sdBueh5jBNkfPy9oKGSmO/tPSxxhxbDUnfazF0+d0j2Pby9fyqBtHhdlUOMPo9hNPpc5JBuWeg15xVLtYq51nLDYHkTjoEkfNHV7zVEOwOYjEQfs4Km/vymerzOYgEgeROIjEQXR4u/1Y1vC5lL7pW+vX/FdsDiJxEImDSBxE4qB9HFdPL0tVlc9Wmc1BJA56vZG64Ouf3l19MZuDSBz0iqPaDq92nrHYHHSMo87FWuckg9rPOpUKZxjdfsrZKGMV7jnYIo6tLl9rY4zN0X9OyhjpYaXntJQx6v8+b/qyiyzGviFtNz9lzPDXSospKqMdn7dC5JOaqBrHD5/xVlCVOCjI0+dE4iASB5E4iMRBJA4icRCJg0gcROIgEgeROIjEQSQOInEQiYNIHETiIBIHkThYki9T3mmUHTCnVgAAAABJRU5ErkJggg==','base64');
    switch(key) {
      case 'GET /api/workspace':return reply({notes:require('node:fs').existsSync('comms-empty-notes')?[]:[note],
        ...(richChat?{servers:[sampleServer],tasks:[assigned,{...assigned,id:'done',title:'Old assignment',status:'done'},
          {...assigned,id:'backlog',title:'Deferred assignment',status:'backlog'}]}:{})});
      case 'PUT /api/servers/demo-host': {
        const value=await body();
        if(value.revision!==sampleServer.revision || value.title!==sampleServer.title || value.provider!==sampleServer.provider ||
            value.description!==sampleServer.description || JSON.stringify(value.addresses)!==JSON.stringify(sampleServer.addresses) ||
            value.deployments?.length!==2 || JSON.stringify(value.deployments[0])!==JSON.stringify(sampleServer.deployments[0]) ||
            value.deployments[1].projectId!=='other'||value.deployments[1].role!=='secondary-role'||value.deployments[1].address!=='other.example.invalid')return reply({},409);
        sampleServer.deployments=value.deployments;
        sampleServer.revision++;
        mark('sample-bound');return reply({ok:true});
      }
      case 'PUT /api/notes/qa-note': {
        const value=await body();
        if(value.revision!==note.revision||value.title!==note.title)return reply({},409);
        note.body=value.body;note.revision++;mark('note-edited');return reply({ok:true});
      }
      case 'GET /api/tasks/orbit-42/attachments/gallery':mark('gallery-file');return reply(image);
      case 'GET /api/projects/orbit/preview':return reply(image);
      case 'GET /api/mail/accounts':return reply({accounts:require('node:fs').existsSync('comms-empty-mail')?[]:boxes,available:[]});
      case 'GET /api/mail/inbox':
        if(url.searchParams.has('before')){
          if(url.searchParams.get('before')!=='older/+?')return reply({},400);
          mark('comms-older');return reply({messages:[shared],nextCursor:null,unavailable:[]});
        }
        mark('comms-combined');return reply({messages:[owner],nextCursor:'older/+?',unavailable:[{accountId:'offline',label:'Unavailable desk'}]});
      case 'GET /api/mail/accounts/review/messages/17/attachments/2': {
        if(url.searchParams.get('folder')!=='inbox')return reply({},400);
        mark('comms-inline-image');return reply(image);
      }
      case 'GET /api/mail/accounts/review/messages/17':
      case 'GET /api/mail/accounts/studio/messages/17': {
        if(url.searchParams.get('folder')!=='inbox')return reply({},400);
        const item=key.includes('/review/')?shared:owner;
        mark('comms-read-'+item.accountId);
        const readingBody=richChat && item===owner ? '. '+('A project update covers the current work, open questions and planned dates. '.repeat(9)) : '';
        return reply({...item,text:'Body for '+item.accountLabel+readingBody,attachments:[{id:'1',name:'sample.txt',mime:'text/plain',size:7},...(item===shared?[{id:'2',name:'sample-layout.png',mime:'image/png',size:image.length}]:[])]});
      }
      case 'GET /api/mail/accounts/studio/messages': {
        const folder=url.searchParams.get('folder');
        if(folder==='sent'&&sent)return reply({messages:[{...owner,unread:false,subject:'Receipt from fixture'}]});
        if(folder==='drafts'&&draft)return reply({messages:[{...owner,unread:false,subject:'Draft from fixture'}]});
        return reply({messages:folder==='inbox'?[owner]:[]});
      }
      case 'POST /api/mail/accounts/studio/send': {
        const value=await body();
        if(value.replyToId!=='17'||value.replyFolder!=='inbox'||value.to!==owner.from||value.text!=='Sample reply from QA'||!uuid(value.requestId)||sent)return reply({},400);
        sent=true;mark('comms-sent');return reply({ok:true});
      }
      case 'POST /api/mail/accounts/studio/draft': {
        const value=await body();
        if(value.subject!=='Draft from fixture'||value.text!=='Unsent test note')return reply({},400);
        draft=true;mark('comms-draft');return reply({ok:true});
      }
      case 'GET /api/chat':return reply({...chatState(),people:[{username:'Peer',name:'Team peer'},...(richChat?[{username:'New',name:'New colleague'}]:[])],threads:[]});
      case 'GET /api/chat/New/messages':return reply({messages:[],nextCursor:null,capabilities,conversationVersion:0});
      case 'GET /api/chat/Peer/messages': {
        const state=chatState();
        if(richChat && !messages.includes(peerUpdate))mark('rich-peer-delete-read');
        return reply({...state,messages,nextCursor:null});
      }
      case 'POST /api/chat/Peer/read': {
        const value=await body();
        const readable=richChat?messages:[firstMessage];
        if(!readable.some(message=>message.id===value.throughId))return reply({},400);
        mark('comms-chat-read');return reply({ok:true});
      }
      case 'POST /api/chat/Peer/messages/compose':
      case 'POST /api/chat/Peer/messages': {
        if(richChat!==url.pathname.endsWith('/compose'))return reply({},404);
        const value=await body();
        if(richChat){
          mark('rich-create-attempt');
          if(require('node:fs').existsSync('comms-old-compose')){
            rejectedRequestId=value.requestId;mark('rich-rollback-404');return reply({},404);
          }
          if(rejectedRequestId!==null && rejectedRequestId!==value.requestId)return reply({},409);
          if(!uuid(value.requestId) || value.text!=='**Synthetic team reply**' ||
              typeof value.format!=='string' || !value.format || /^(plain|text)$/i.test(value.format) ||
              value.taskId || value.checklistItemId || messages.some(message=>message.id==='fixture2'))return reply({},400);
          const attachments=parseAttachments(value.attachments);
          if(!attachments)return reply({},400);
          const message={id:'fixture2',sender:'Sample',text:value.text,format:value.format,attachments,
            revision:1,taskId:null,checklistItemId:null,createdAt:'2026-01-20T09:01:00Z'};
          messages.push(message);
          conversationVersion++;
          mark('comms-chat-sent');
          return reply(message);
        }
        if(value.text!=='Synthetic team reply'||!uuid(value.requestId)||messages.length!==1)return reply({},400);
        const message={id:'fixture2',sender:'Sample',text:value.text,taskId:null,createdAt:'2026-01-20T09:01:00Z'};
        messages.push(message);mark('comms-chat-sent');return reply(message);
      }
      default: {
        const route=richChat && /^\/api\/chat\/Peer\/messages\/([^/]+)(?:\/attachments\/([^/]+))?$/.exec(url.pathname);
        if(route){
          const message=messages.find(message=>message.id===route[1]);
          if(!message)return reply({},404);
          if(req.method==='GET' && route[2] && message.attachments.some(file=>file.id===route[2])){
            mark('rich-inline-png');
            return reply(files.get(route[2]));
          }
          if(!route[2] && ['PATCH','DELETE'].includes(req.method)){
            if(message.sender!=='Sample')return reply({},403);
            const value=await body();
            if(value.revision!==message.revision)return reply({},409);
            if(req.method==='DELETE'){
              messages.splice(messages.indexOf(message),1);
              conversationVersion++;
              mark('rich-deleted');
              return reply({ok:true});
            }
            if(value.text!=='**Edited team reply**' || value.format!==message.format ||
                value.taskId || value.checklistItemId)return reply({},400);
            const attachments=parseAttachments(value.attachments,message.attachments);
            if(!attachments)return reply({},400);
            Object.assign(message,{text:value.text,attachments,revision:message.revision+1});
            conversationVersion++;
            mark('rich-edited');
            return reply(message);
          }
        }
        mark('unexpected-comms-call');return reply({},404);
      }
    }
  };
};
