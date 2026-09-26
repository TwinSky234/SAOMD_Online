#!/usr/bin/env python3
"""Compile verified normal and Step-Up Scout contracts into one SQL transaction."""
from __future__ import annotations
import argparse, json, re, sys
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
ART=re.compile(r'^\\d+_scout_top(?:_s)?\\.png$')
COUNTS={1,10,11}
MAX=2_147_483_647

class ContractError(ValueError): pass
def req(ok,msg):
    if not ok: raise ContractError(msg)
def integer(v,name,low=0,high=MAX):
    req(type(v) is int and low<=v<=high,f'{name}: invalid integer'); return v
def text(v,name,n=4000):
    req(isinstance(v,str) and 1<=len(v)<=n,f'{name}: invalid string'); return v
def q(v): return "'" + str(v).replace("'","''") + "'"
def j(v): return q(json.dumps(v,separators=(',',':'),ensure_ascii=False))+"::jsonb"

def normalize(raw,path):
    where=str(path); req(isinstance(raw,dict),f'{where}: object required')
    for k in ('schema_version','id','name','source_target_id','art_file','rules_note','mode','sources','pool'):
        req(k in raw,f'{where}: missing {k}')
    req(raw['schema_version']==1,f'{where}: unsupported schema')
    bid=text(raw['id'],f'{where}.id',100); name=text(raw['name'],f'{where}.name',255)
    source=integer(raw['source_target_id'],f'{where}.source_target_id',1)
    art=text(raw['art_file'],f'{where}.art_file',255); req(ART.fullmatch(art),f'{where}: invalid art file')
    note=text(raw['rules_note'],f'{where}.rules_note')
    active=raw.get('active',True); req(type(active) is bool,f'{where}: active must be bool')
    sources=raw['sources']; req(isinstance(sources,list) and sources and all(isinstance(x,str) and x for x in sources),f'{where}: sources required')
    pool=raw['pool']; req(isinstance(pool,list) and pool,f'{where}: pool required')
    seen=set(); normalized=[]
    for i,row in enumerate(pool):
        req(isinstance(row,dict) and set(row)=={'character_id','weight'},f'{where}.pool[{i}]: character_id/weight required')
        cid=integer(row['character_id'],f'{where}.pool[{i}].character_id',1)
        weight=integer(row['weight'],f'{where}.pool[{i}].weight',1)
        req(cid not in seen,f'{where}: duplicate character {cid}'); seen.add(cid)
        normalized.append({'character_id':cid,'weight':weight})
    mode=raw['mode']; req(mode in ('normal','step_up'),f'{where}: invalid mode')
    draw=None; steps=None
    if mode=='normal':
        req('step_rules' not in raw,f'{where}: normal cannot have step_rules')
        r=raw.get('draw_options'); req(isinstance(r,dict) and set(r)=={'revision','options'},f'{where}: invalid draw_options')
        rev=integer(r['revision'],f'{where}.revision',1); opts=[]; counts=set()
        req(isinstance(r['options'],list) and r['options'],f'{where}: options required')
        for i,o in enumerate(r['options']):
            req(isinstance(o,dict) and set(o)=={'count','cost'},f'{where}.option[{i}]: count/cost required')
            c=integer(o['count'],f'{where}.option[{i}].count',1,11); cost=integer(o['cost'],f'{where}.option[{i}].cost')
            req(c in COUNTS and c not in counts,f'{where}: invalid/duplicate count'); counts.add(c); opts.append({'count':c,'cost':cost})
        draw={'revision':rev,'provenance':'historical_verified','sources':sources,'options':opts}
        cost=raw.get('display_cost',next((o['cost'] for o in opts if o['count']==1),opts[0]['cost']))
    else:
        req('draw_options' not in raw,f'{where}: step_up cannot have draw_options')
        r=raw.get('step_rules'); req(isinstance(r,dict) and set(r)=={'revision','repeat_from','steps'},f'{where}: invalid step_rules')
        rev=integer(r['revision'],f'{where}.revision',1); rawsteps=r['steps']
        req(isinstance(rawsteps,list) and 1<=len(rawsteps)<=100,f'{where}: invalid steps')
        repeat=r['repeat_from']; req(repeat is None or (type(repeat) is int and 1<=repeat<=len(rawsteps)),f'{where}: invalid repeat_from')
        out=[]
        for n,s in enumerate(rawsteps,1):
            req(isinstance(s,dict) and set(s)=={'cost','count','weights','guarantee'},f'{where}.step[{n}]: invalid fields')
            scost=integer(s['cost'],f'{where}.step[{n}].cost'); count=integer(s['count'],f'{where}.step[{n}].count',1,11); req(count in COUNTS,f'{where}.step[{n}]: invalid count')
            weights=s['weights']; req(isinstance(weights,dict) and weights,f'{where}.step[{n}]: weights required')
            nw={}
            for key,w in weights.items():
                req(isinstance(key,str) and key.isdigit() and int(key) in seen,f'{where}.step[{n}]: unknown pool ID {key}')
                nw[key]=integer(w,f'{where}.step[{n}].weight[{key}]',1)
            g=s['guarantee']; ng=None
            if g is not None:
                req(isinstance(g,dict) and set(g)=={'count','ids'},f'{where}.step[{n}]: invalid guarantee')
                gc=integer(g['count'],f'{where}.step[{n}].guarantee.count',1,count); ids=g['ids']
                req(isinstance(ids,list) and ids and len(ids)==len(set(ids)) and all(type(x) is int and str(x) in nw for x in ids),f'{where}.step[{n}]: guarantee must be unique subset')
                ng={'count':gc,'ids':ids}
            out.append({'cost':scost,'count':count,'weights':nw,'guarantee':ng})
        steps={'revision':rev,'provenance':'historical_verified','sources':sources,'repeat_from':repeat,'steps':out}
        cost=raw.get('display_cost',out[0]['cost'])
    cost=integer(cost,f'{where}.display_cost')
    return {'id':bid,'name':name,'source_target_id':source,'art_file':art,'rules_note':note,'active':active,'cost':cost,'mode':mode,'pool':normalized,'draw_options':draw,'step_rules':steps}

def load(directory):
    files=sorted(directory.glob('*.json')); req(files,f'No verified contracts in {directory}')
    out=[]; ids=set(); identities=set()
    for p in files:
        c=normalize(json.loads(p.read_text(encoding='utf-8')),p)
        req(c['id'] not in ids,f"duplicate banner id {c['id']}")
        ident=(c['source_target_id'],c['art_file']); req(ident not in identities,f'duplicate identity {ident}')
        ids.add(c['id']); identities.add(ident); out.append(c)
    return out

def roster_check(contracts,roster):
    masters=set(json.loads(roster.read_text(encoding='utf-8'))['masters'])
    for c in contracts:
        missing=sorted({r['character_id'] for r in c['pool']}-masters)
        req(not missing,f"{c['id']}: masters missing from build-555 roster: {missing[:20]}")

def compile_sql(contracts):
    lines=['BEGIN;']
    for c in contracts:
        lines.append(f"-- {c['id']} ({c['mode']})")
        lines.append("DO $$ BEGIN IF EXISTS (SELECT 1 FROM saomd.banners WHERE id="+q(c['id'])+" OR (provenance='historical_verified' AND historical_source_id="+str(c['source_target_id'])+" AND historical_art_file="+q(c['art_file'])+")) THEN RAISE EXCEPTION 'historical banner already exists: "+c['id'].replace("'","")+"'; END IF; END $$;")
        draw='NULL' if c['draw_options'] is None else j(c['draw_options'])
        step='NULL' if c['step_rules'] is None else j(c['step_rules'])
        lines.append("INSERT INTO saomd.banners(id,name,cost,active,rules_note,step_rules,provenance,historical_source_id,historical_art_file,draw_options) VALUES ("+
            ",".join([q(c['id']),q(c['name']),str(c['cost']),'TRUE' if c['active'] else 'FALSE',q(c['rules_note']),step,q('historical_verified'),str(c['source_target_id']),q(c['art_file']),draw])+");")
        values=','.join("("+q(c['id'])+","+str(r['character_id'])+","+str(r['weight'])+")" for r in c['pool'])
        lines.append("INSERT INTO saomd.banner_pool(banner_id,character_id,weight) VALUES "+values+";")
    lines.append('COMMIT;')
    return '\\n'.join(lines)+'\\n'

def main(argv=None):
    p=argparse.ArgumentParser()
    p.add_argument('--contracts',type=Path,default=ROOT/'catalog'/'historical_verified')
    p.add_argument('--roster',type=Path,default=ROOT/'client'/'client555_roster.json')
    p.add_argument('--output',type=Path,default=ROOT/'generated'/'historical_verified_population.sql')
    args=p.parse_args(argv)
    try:
        contracts=load(args.contracts); roster_check(contracts,args.roster)
        args.output.parent.mkdir(parents=True,exist_ok=True); args.output.write_text(compile_sql(contracts),encoding='utf-8')
        print(json.dumps({'contracts':len(contracts),'normal':sum(c['mode']=='normal' for c in contracts),'step_up':sum(c['mode']=='step_up' for c in contracts),'pool_rows':sum(len(c['pool']) for c in contracts),'output':str(args.output)},indent=2))
        return 0
    except (ContractError,json.JSONDecodeError,KeyError) as e:
        print('ERROR:',e,file=sys.stderr); return 2
if __name__=='__main__': raise SystemExit(main())
