import json
from pathlib import Path
import pytest
from fb.fb import Builder,Data,Schema,tojson
from tools.flatbuffer import Decoder,DecodeError

ROOT=Path(__file__).resolve().parents[1]

def schema():
    return {'roottype':'root','types':[{'name':'root','type':'table','fields':[{'name':'items','type':['item']}]},{'name':'item','type':'table','fields':[{'name':'id','type':'uint32'},{'name':'name','type':'string'},{'name':'values','type':['uint16']}]}]}

@pytest.mark.parametrize('mode',['utf8','xxtea'])
def test_roundtrip_against_uploaded_builder(mode):
    s=schema();original=Schema();original.types=s['types'];original.roottype='root'
    value={'items':[{'id':12,'name':'Kirito キリト','values':[1,2,65535]},{'id':13,'name':'','values':[]}]}
    builder=Builder(original,mode);pos=builder.writeObject(value,'root');builder.writeOffset(pos)
    raw=builder.getData()
    assert Decoder(raw,s,mode).decode()==value
    assert tojson(Data(raw,mode,original).getRoot())==value

@pytest.mark.parametrize('data',[b'',b'\xff'*8,b'CCZp'+b'\x00'*20])
def test_malformed_fails(data):
    with pytest.raises(DecodeError):Decoder(data,schema()).decode()

def test_real_diamond_matches_original_present_fields():
    path=ROOT/'split_InstallTimeAssetPack/assets/diamond_cost.bin'
    if not path.exists():pytest.skip('Asset pack not present')
    s=json.loads((ROOT/'fb/diamond_cost.schema').read_text())
    original=Schema();original.types=s['types'];original.roottype=s['roottype']
    expected=tojson(Data(path.read_bytes(),'xxtea',original).getRoot())
    actual=Decoder(path.read_bytes(),s).decode()
    def compare(a,b):
        if isinstance(a,dict):
            for k,v in a.items():compare(v,b[k])
        elif isinstance(a,list):
            assert len(a)==len(b)
            for x,y in zip(a,b):compare(x,y)
        else:assert a==b
    compare(expected,actual)

def test_unknown_fields_are_reported_not_invented():
    s=schema();original=Schema();original.types=s['types'];original.roottype='root'
    builder=Builder(original,'utf8');pos=builder.writeObject({'items':[{'id':1,'name':'x','values':[]}]},'root');builder.writeOffset(pos)
    s['types'][1]['fields'][1]['type']=None
    decoder=Decoder(builder.getData(),s,'utf8');result=decoder.decode()
    assert 'name' not in result['items'][0]
    assert 'item.name' in decoder.omitted
