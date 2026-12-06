from tools.harvest_historical_research import extract_candidates, merge_candidates, completeness


def test_extracts_base_rates_and_prices():
    text = """
    Scout rates: 4 star 4%, 3 star 25%, 2 star 71%.
    Single scout 25 Memory Diamonds. 11x scout 250 Memory Diamonds.
    """
    c = extract_candidates(text)
    assert c["rarity_rate_candidates"]["4_star"] == [4.0]
    assert c["rarity_rate_candidates"]["3_star"] == [25.0]
    assert c["rarity_rate_candidates"]["2_star"] == [71.0]
    assert c["price_candidates"]["single"] == [25]
    assert c["price_candidates"]["eleven"] == [250]


def test_extracts_step_cost_and_guarantee_text():
    text = "Step 1 costs 125 Memory Diamonds. Step 2 250 MD. Step 5 guaranteed ★6 character."
    c = extract_candidates(text)
    assert c["step_cost_candidates"]["1"] == [125]
    assert c["step_cost_candidates"]["2"] == [250]
    assert c["guarantee_text_candidates"]


def test_merge_and_completeness():
    pages = [
        {"candidates": extract_candidates("4 star 4% 3 star 25% 2 star 71%")},
        {"candidates": extract_candidates("single 25 MD and 11x 250 MD")},
    ]
    merged = merge_candidates(pages)
    found, missing = completeness(merged)
    assert "base_rarity_rates" in found
    assert "single_and_11x_prices" in found
    assert "step_cost_evidence" in missing
