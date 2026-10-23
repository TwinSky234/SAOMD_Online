import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
const env={...process.env,SAOMD_PGLITE_MODULE:fileURLToPath(import.meta.resolve('@electric-sql/pglite'))};
const files=['quest_runs_v88.test.mjs','quest_run_preflight_v88.test.mjs','earned_inventory_v89.test.mjs','quest_rewards_v89.test.cjs','quest_rewards_v90.test.cjs','quest_rewards_v91.test.cjs','quest_rewards_v92.test.cjs','quest_rewards_v94.test.cjs'].map(n=>fileURLToPath(new URL('../../tests/'+n,import.meta.url)));
const r=spawnSync(process.execPath,['--test',...files],{env,stdio:'inherit'});process.exit(r.status??1);
