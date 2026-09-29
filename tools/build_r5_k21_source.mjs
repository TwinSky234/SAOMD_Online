/* R5 K2.1 standalone Gadget entrypoint: explicit Frida 17 Java bridge.
 * This is a BUILD TOOL only; output must be passed to frida-compile (NOT
 * embedded as uncompiled ESM into the Android Gadget).
 *
 * Original working K1 source is imported by exact SHA-pinned K2 assembler.
 */
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import crypto from 'node:crypto';
import {buildK2Source} from './build_r5_k2_integrated_source.mjs';

const sha=x=>crypto.createHash('sha256').update(x).digest('hex');
export function buildK21Entrypoint(){
 const original=buildK2Source();
 const source="/* R5 K2.1: Frida17 Java bundled explicitly. */\n"+
              "/// <reference types=\"frida-gum\" />\n"+
              "import Java from 'frida-java-bridge';\n"+
              original.source;
 if(!source.includes("import Java from 'frida-java-bridge'")||
    !source.includes("k1Init(stage);")||
    source.includes("Interceptor.replace(")||
    source.includes("Memory.patchCode(")||
    source.includes("pm clear"))
   throw Error('K2.1 source composition/policy drift');
 return Object.freeze({
   source,sourceSha256:sha(Buffer.from(source,'utf8')),
   previousK1AgentSha256:original.installedWorkingK1Sha256,
   explicitFrida17JavaBridgeRequired:true,
   importedJavaBridgePackage:'frida-java-bridge',
   signedApkBuilt:false,actuallyInstalled:false
 });
}
const thisFile=fileURLToPath(import.meta.url);
if(process.argv[1]&&path.resolve(process.argv[1])===thisFile){
 if(process.argv.length!==4||process.argv[2]!=='--output')
  throw Error('Usage: node tools/build_r5_k21_source.mjs --output <NEW /stage/entrypoint.mjs>');
 const target=path.resolve(process.argv[3]);
 if(!target.endsWith('.mjs')||!fs.existsSync(path.dirname(target))||fs.existsSync(target))
  throw Error('Only a NEW stage .mjs output in an existing directory is allowed');
 const r=buildK21Entrypoint();
 fs.writeFileSync(target,r.source,{encoding:'utf8',flag:'wx'});
 console.log(JSON.stringify({...r,source:undefined,output:target},null,2));
 console.log('PASS: K2.1 source only; requires frida-compile Java bridge bundling before Gadget use.');
}
