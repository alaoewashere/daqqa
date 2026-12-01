import {randomBytes} from 'node:crypto';import {createRequire} from 'node:module';import {writeFile,access} from 'node:fs/promises';
const require=createRequire(new URL('../services/dispatcher/package.json',import.meta.url));const webpush=require('web-push');
const path=new URL('../services/dispatcher/.env.local',import.meta.url);try{await access(path);throw Error('Secrets file already exists; refusing to rotate keys accidentally.')}catch(e){if(e.code!=='ENOENT')throw e}
const keys=webpush.generateVAPIDKeys();await writeFile(path,`DEVICE_ENCRYPTION_KEY=${randomBytes(32).toString('hex')}\nVAPID_PUBLIC_KEY=${keys.publicKey}\nVAPID_PRIVATE_KEY=${keys.privateKey}\n`,{mode:0o600});console.log('Notification secrets generated in ignored dispatcher env file. Values not printed.');
