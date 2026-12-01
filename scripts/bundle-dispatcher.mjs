import {createRequire} from 'node:module';import {mkdir} from 'node:fs/promises';
const require=createRequire(import.meta.url);const tsxRequire=createRequire(require.resolve('tsx/package.json'));const {build}=tsxRequire('esbuild');
await mkdir('apps/web/dispatcher',{recursive:true});await build({entryPoints:['services/dispatcher/src/index.ts'],bundle:true,platform:'node',target:'node24',format:'esm',outfile:'apps/web/dispatcher/worker.mjs',banner:{js:"import { createRequire as __createRequire } from 'node:module'; const require = __createRequire(import.meta.url);"}});
