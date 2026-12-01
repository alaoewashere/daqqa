import {connect,type ClientHttp2Session} from 'node:http2';import {createPrivateKey,sign} from 'node:crypto';
// https://developer.apple.com/documentation/usernotifications/establishing-a-token-based-connection-to-apns
export class Apns {
 private session?:ClientHttp2Session;private jwt='';private jwtAt=0;
 constructor(private cfg:{teamId:string;keyId:string;privateKey:string;production:boolean;bundleId:string}){}
 private bearer(){const now=Math.floor(Date.now()/1000);if(this.jwt&&now-this.jwtAt<3000)return this.jwt;const h=Buffer.from(JSON.stringify({alg:'ES256',kid:this.cfg.keyId})).toString('base64url'),p=Buffer.from(JSON.stringify({iss:this.cfg.teamId,iat:now})).toString('base64url');const input=`${h}.${p}`;this.jwt=`${input}.${sign('sha256',Buffer.from(input),{key:createPrivateKey(this.cfg.privateKey.replace(/\\n/g,'\n')),dsaEncoding:'ieee-p1363'}).toString('base64url')}`;this.jwtAt=now;return this.jwt}
 async send(token:string,target:'clip'|'app',payload:unknown,urgent:boolean):Promise<number>{
  if(!this.session||this.session.closed||this.session.destroyed){this.session=connect(this.cfg.production?'https://api.push.apple.com':'https://api.sandbox.push.apple.com');this.session.on('error',()=>{});this.session.on('goaway',()=>{this.session?.close()})}
  const session=this.session;
  return new Promise((resolve,reject)=>{const req=session.request({':method':'POST',':path':`/3/device/${token}`,authorization:`bearer ${this.bearer()}`,'apns-push-type':'liveactivity','apns-topic':`${this.cfg.bundleId}${target==='clip'?'.Clip':''}.push-type.liveactivity`,'apns-priority':urgent?'10':'5','apns-expiration':String(Math.floor(Date.now()/1000)+600)});let status=0;req.setTimeout(10000,()=>req.destroy(Error('APNS_TIMEOUT')));req.on('response',h=>{status=Number(h[':status'])});req.on('data',()=>{});req.on('error',reject);req.on('end',()=>resolve(status));req.end(JSON.stringify(payload))})
 }
 close(){this.session?.close()}
}
