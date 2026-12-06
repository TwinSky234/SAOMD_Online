"""Generate the native pins from Weapon Scout's canonical step definitions."""

import argparse
import json
import re
from pathlib import Path


def build(pins: list[dict]) -> str:
    output = ["#pragma once", "", "namespace saomd {", "// Generated from the restored step-up Weapon Scout catalogues."]
    rotations = []
    for pin in pins:
        source = pin["sourceTargetId"]
        client = pin["clientId"]
        assert client == 1700000 + source and re.fullmatch(r"[a-f0-9]{64}", pin["digest"])
        assert 0 <= pin["repeatFrom"] <= len(pin["steps"]) <= 16
        prefix = f"WeaponStepUp{source}"
        pool, featured = pin["r4Pool"], pin["featured"]
        assert len(set(pool)) == len(pool) and len(set(featured)) == len(featured)
        assert pool and featured and set(featured) <= set(pool)
        output.append(f"inline constexpr ArchivedWeaponMaster {prefix}Pool[]={{" +
                      ",".join(f"{{{item},4}}" for item in pool) + "};")
        output.append(f"inline constexpr std::uint32_t {prefix}Featured[]={{" +
                      ",".join(map(str, featured)) + "};")
        weights = pin.get("r4Weights")
        weight_pointer = ""
        if weights is not None:
            assert len(weights) == len(pool) and all(type(weight) is int and 1 <= weight <= 100 for weight in weights)
            name = f"{prefix}Weights"
            output.append(f"inline constexpr std::uint32_t {name}[]={{" + ",".join(map(str, weights)) + "};")
            weight_pointer = "," + name
        steps = []
        for index, step in enumerate(pin["steps"], 1):
            assert 1 <= step["cost"] <= 2147483647 and 0 <= step["r4BasisPoints"] <= 7500
            assert 0 <= step["guaranteedCount"] <= 11 and 0 <= step["maxR4"] <= 11
            assert not step["maxR4"] or step["guaranteedCount"] <= step["maxR4"]
            assert re.fullmatch(r"[a-zA-Z0-9_.-]+[.]png", step["artKey"])
            guaranteed = step["guaranteedEquipmentIds"]
            assert set(guaranteed) <= set(pool)
            pointer = "nullptr,0"
            if guaranteed:
                name = f"{prefix}Step{index}Guarantee"
                output.append(f"inline constexpr std::uint32_t {name}[]={{" +
                              ",".join(map(str, guaranteed)) + "};")
                pointer = f"{name},std::size({name})"
            values = [step[key] for key in ("cost", "r4BasisPoints", "guaranteedCount", "maxR4")]
            steps.append(" {" + ",".join(map(str, values)) + f",{json.dumps(step['artKey'])},{pointer}}},")
        output.extend([f"inline constexpr ArchivedWeaponStep {prefix}Steps[]={{", *steps, "};"])
        rotations.append(f" {{{client},{json.dumps(pin['digest'])},{json.dumps(pin['steps'][0]['artKey'])},"
                         f"{json.dumps(pin['title'])},{prefix}Pool,std::size({prefix}Pool),400,"
                         f"{prefix}Steps,std::size({prefix}Steps),{pin['revision']},{pin['repeatFrom']},"
                         f"{prefix}Featured,std::size({prefix}Featured){weight_pointer}}},")
    return "\n".join([*output, "inline constexpr ArchivedWeaponRotation RestoredWeaponStepUpRotations[]={",
                       *rotations, "};", "}", ""])


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("pins", type=Path)
    parser.add_argument("header", type=Path)
    args = parser.parse_args()
    args.header.write_text(build(json.loads(args.pins.read_text(encoding="utf-8"))), encoding="utf-8", newline="\n")
