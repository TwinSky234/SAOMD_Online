from tools.build_standard_fallbacks import (
    build_normal,
    build_step,
    completed_draft_pool,
    detect_free,
    detect_step_up,
)

PILOT={
    "pool":[
        {"id":12001,"weight":10},
        {"id":13001,"weight":20},
    ],
    "step_rules":{
        "revision":1,
        "provenance":"personal",
        "sources":["pilot"],
        "repeat_from":2,
        "side_options":[{"count":1,"cost":25}],
        "steps":[
            {"cost":125,"count":11,"weights":{"12001":1,"13001":1},"guarantee":None},
            {"cost":250,"count":11,"weights":{"12001":1,"13001":1},"guarantee":None},
        ],
    },
}

def test_normal_standard_costs():
    c=build_normal(20001,"20001_scout_top.png","Normal",PILOT,False)
    assert c["draw_options"]["options"]==[{"count":1,"cost":25},{"count":11,"cost":250}]
    assert c["provenance"]=="personal_standard_fallback"

def test_free_normal_is_zero():
    c=build_normal(20001,"20001_scout_top.png","Free",PILOT,True)
    assert all(x["cost"]==0 for x in c["draw_options"]["options"])

def test_step_uses_tested_template_and_can_be_free():
    c=build_step(21181,"21181_scout_top_s.png","Step",PILOT,True)
    assert c["step_rules"]["repeat_from"]==2
    assert all(x["cost"]==0 for x in c["step_rules"]["steps"])
    assert all(x["cost"]==0 for x in c["step_rules"]["side_options"])

def test_detects_step_and_free_from_evidence():
    e={"merged_candidates":{"step_cost_candidates":{"1":[125]},"free_scout_candidates":["free scout"]}}
    assert detect_step_up(e,"","x.png") is True
    assert detect_free(e) is True


def test_completed_draft_pool_merges_extra_weight_additively():
    draft={
        "base_pools":{"all":[
            {"character_id":164010,"weight":1801},
            {"character_id":12001,"weight":295455},
        ]},
        "entries":{"20034":{
            "base_pool":"all",
            "extra_pool":[{"character_id":164010,"weight":5403},{"character_id":25001,"weight":3000}],
            "complete":True,
        }},
    }
    assert completed_draft_pool(draft,20034)==[
        {"character_id":164010,"weight":7204},
        {"character_id":12001,"weight":295455},
        {"character_id":25001,"weight":3000},
    ]


def test_incomplete_draft_pool_is_not_enabled():
    draft={
        "base_pools":{"all":[{"character_id":12001,"weight":1}]},
        "entries":{"20034":{"base_pool":"all","extra_pool":[],"complete":False}},
    }
    assert completed_draft_pool(draft,20034) is None
