#!/usr/bin/env python3
"""Compute a priced line-item list and total for a build, using data/parts.json.

Usage: scripts/price_build.py builds/dual-epyc.json
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load_parts():
    with open(ROOT / "data" / "parts.json") as f:
        return {p["id"]: p for p in json.load(f)}


def main():
    if len(sys.argv) != 2:
        sys.exit(f"usage: {sys.argv[0]} <build.json>")

    parts = load_parts()
    with open(sys.argv[1]) as f:
        build = json.load(f)

    print(f"{build['name']}: {build['description']}")
    if "intent" in build:
        print(f"Intent: {build['intent']}")
    if "integration_notes" in build:
        print("Integration notes:")
        for note in build["integration_notes"]:
            print(f"  - {note}")
    if "model_sizing" in build:
        print("Model sizing:")
        for note in build["model_sizing"]:
            print(f"  - {note}")
    print()
    total = 0.0
    for item in build["items"]:
        part = parts[item["part_id"]]
        qty = item["qty"]
        price = part["offers"][0]["price_usd"]
        line_total = price * qty
        total += line_total
        note = f" ({item['note']})" if "note" in item else ""
        print(f"{qty:>3} x {part['name']:<55} @ ${price:>8.2f} = ${line_total:>10.2f}{note}")

    print(f"\n{'TOTAL':>65} ${total:>10.2f}")


if __name__ == "__main__":
    main()
