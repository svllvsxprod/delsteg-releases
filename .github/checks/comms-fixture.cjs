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
  const note={id:'qa-note',revision:1,title:'Window sample note',type:'text',body:'Initial sample'};
  let sent=false, draft=false;
  const uuid = value => typeof value==='string' && /^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(value);
  return async function serve(req,send) {
    const url=new URL(req.url,'https://localhost');
    if(!/^\/api\/(mail|chat)(\/|$)/.test(url.pathname)&&!['/api/projects/orbit/preview','/api/workspace','/api/notes/qa-note','/api/tasks/orbit-42/attachments/gallery'].includes(url.pathname))return false;
    const reply=(value,status=200)=>{send(value,status);return true;};
    const body=async()=>{let text='';for await(const part of req)text+=part;return JSON.parse(text);};
    const key=req.method+' '+url.pathname;
    const image=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAALQAAABYCAIAAADTKUqcAAABz0lEQVR4nO3dwUkDQRTH4U1IAZYgePakZViEDdmD9YglePDsyRK8iAjJP0LYmX0zft9RREbeb1/WhJjdzd3DAqfsT34VxME54iASB5E4iMRBJA4icRCJg0gcROIgEgeROIgOSw2vz9fnv+H+8b3XWfi22/Yl+z+bOKaSyeO4oIljKpktjlWy+E0ik9yQrl5Go59J7zjaTVEfAz+sdBueh5jBNkfPy9oKGSmO/tPSxxhxbDUnfazF0+d0j2Pby9fyqBtHhdlUOMPo9hNPpc5JBuWeg15xVLtYq51nLDYHkTjoEkfNHV7zVEOwOYjEQfs4Km/vymerzOYgEgeROIjEQXR4u/1Y1vC5lL7pW+vX/FdsDiJxEImDSBxE4qB9HFdPL0tVlc9Wmc1BJA56vZG64Ouf3l19MZuDSBz0iqPaDq92nrHYHHSMo87FWuckg9rPOpUKZxjdfsrZKGMV7jnYIo6tLl9rY4zN0X9OyhjpYaXntJQx6v8+b/qyiyzGviFtNz9lzPDXSospKqMdn7dC5JOaqBrHD5/xVlCVOCjI0+dE4iASB5E4iMRBJA4icRCJg0gcROIgEgeROIjEQSQOInEQiYNIHETiIBIHkThYki9T3mmUHTCnVgAAAABJRU5ErkJggg==','base64');
    switch(key) {
      case 'GET /api/workspace':return reply({notes:[note]});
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
        return reply({...item,text:'Body for '+item.accountLabel,attachments:[{id:'1',name:'sample.txt',mime:'text/plain',size:7},...(item===shared?[{id:'2',name:'sample-layout.png',mime:'image/png',size:image.length}]:[])]});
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
      case 'GET /api/chat':return reply({people:[{username:'Peer',name:'Team peer'}],threads:[]});
      case 'GET /api/chat/Peer/messages':return reply({messages,nextCursor:null});
      case 'POST /api/chat/Peer/read': {
        const value=await body();
        if(value.throughId!==firstMessage.id)return reply({},400);
        mark('comms-chat-read');return reply({ok:true});
      }
      case 'POST /api/chat/Peer/messages': {
        const value=await body();
        if(value.text!=='Synthetic team reply'||!uuid(value.requestId)||messages.length!==1)return reply({},400);
        const message={id:'fixture2',sender:'Sample',text:value.text,taskId:null,createdAt:'2026-01-20T09:01:00Z'};
        messages.push(message);mark('comms-chat-sent');return reply(message);
      }
      default:mark('unexpected-comms-call');return reply({},404);
    }
  };
};
