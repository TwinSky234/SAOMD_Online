import json
from pathlib import Path
import pytest
from tools.compile_historical_population import ContractError, load, normalize

def normal():
    return {
        "schema_version":1,"id":"historical-test-normal-v1","name":"Normal",
        "source_target_id":12345,"art_file":"12345_scout_top.png",
        "rules_note":"fixture","mode":"normal","sources":["source"],
        "pool":[{"character_id":100,"weight":3},{"character_id":200,"weight":7}],
        "draw_options":{"revision":1,"options":[{"count":1,"cost":25},{"count":11,"cost":250}]}
    }

def step():
    return {
        "schema_version":1,"id":"historical-test-step-v1","name":"Step",
        "source_target_id":23456,"art_file":"23456_scout_top_s.png",
        "rules_note":"fixture","mode":"step_up","sources":["source"],
        "pool":[{"character_id":300,"weight":1},{"character_id":400,"weight":1},{"character_id":500,"weight":1}],
        "step_rules":{"revision":2,"repeat_from":2,"steps":[
            {"cost":125,"count":11,"weights":{"300":8,"400":1,"500":1},"guarantee":None},
            {"cost":250,"count":11,"weights":{"300":4,"400":3,"500":3},"guarantee":{"count":1,"ids":[400,500]}}
        ]}
    }

def test_normal_contract():
    c=normalize(normal(),Path("n.json"))
    assert c["mode"]=="normal" and c["cost"]==25
    assert c["draw_options"]["provenance"]=="historical_verified"
    assert c["step_rules"] is None

def test_step_contract():
    c=normalize(step(),Path("s.json"))
    assert c["mode"]=="step_up" and c["cost"]==125
    assert c["step_rules"]["repeat_from"]==2
    assert c["step_rules"]["steps"][1]["guarantee"]=={"count":1,"ids":[400,500]}

def test_step_rejects_guarantee_outside_pool():
    x=step(); x["step_rules"]["steps"][1]["guarantee"]["ids"]=[999]
    with pytest.raises(ContractError): normalize(x,Path("bad.json"))

def test_normal_rejects_duplicate_count():
    x=normal(); x["draw_options"]["options"].append({"count":11,"cost":200})
    with pytest.raises(ContractError): normalize(x,Path("bad.json"))

def test_directory_rejects_duplicate_identity(tmp_path):
    a=normal(); b=normal(); b["id"]="historical-other-v1"
    (tmp_path/"a.json").write_text(json.dumps(a)); (tmp_path/"b.json").write_text(json.dumps(b))
    with pytest.raises(ContractError): load(tmp_path)
