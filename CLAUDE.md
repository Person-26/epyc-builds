# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A parts database and priced build configurations for used/workstation-tier EPYC-based
compute builds, replacing freeform notes (`Dual EPYC.txt`, `GPU EPYC`). The CPU workstation
builds (dual-epyc, consumer-workstation) are capped at roughly $10k each; the gpu-extension
self-hosting units are not capped - their count and cost scale with the model being hosted.
Datacenter-class accelerators (A100/H100/MI210+) are deliberately excluded. This is data + a small pricing script, not an application — there
is no build/lint/test suite.

## Structure

- `data/parts.json` — the part database. Each part has `id`, `category`, `specs`, `notes`
  (corrections/context carried over from the original freeform notes), and one or more
  `offers` (`price_usd`, `condition`, `source`, `url`, sometimes `price_high_usd` for a
  range).
- `builds/*.json` — build definitions. Each has `name`, `description`, `intent` (the build's
  target workload — cost-effectiveness is judged against a build's *own* intent, not against
  the other build), optional `integration_notes` (physical buildability: PCIe slot budget,
  power delivery, circuit capacity), optional `model_sizing` (which models fit and how many
  units are needed, used by gpu-extension), and `items` (`part_id` + `qty` + optional per-line
  `note`).
- `scripts/price_build.py` — prices a build from the parts database.
- `scripts/extension_power.sh` — software power switch for gpu-extension units (USB relay +
  PCIe hot-remove/rescan); runs on the built host, not part of pricing.

## Commands

```
python3 scripts/price_build.py builds/dual-epyc.json
python3 scripts/price_build.py builds/gpu-extension.json
python3 scripts/price_build.py builds/consumer-workstation.json
```

No build step, lint, or test suite — this is a data repo. Pure stdlib Python 3 (`json`,
`sys`, `pathlib`), no dependencies to install.

## Working in this repo

- **Pricing script always uses `offers[0]`** (`part["offers"][0]["price_usd"]`) — the first
  offer in a part's list is the one that counts toward build totals. If you add or reorder
  offers, the first entry must be the one you want priced.
- **Adding a build**: create `builds/<name>.json` referencing existing `part_id`s from
  `data/parts.json` (add new parts there first if needed), then price it with the script.
- **Every price claim needs multi-source verification before being written into `notes` or
  `offers`.** A single-listing price previously caused a 2.6x error (EPYC 7763) that cascaded
  into a full re-verification pass across the whole database — some parts were understated by
  5-8x (e.g. DDR4-3200 RAM), others overstated. When updating a price, triangulate across
  independent listings/sources and record what changed and why in the part's `notes` field —
  don't just overwrite the number silently.
- **`integration_notes` in a build file are load-bearing, not decorative.** They encode
  physical-buildability constraints verified against real spec sheets/manuals: PCIe slot
  counts (e.g. the H11DSI's 5 slots: 4 hang off CPU1, and each pair of gpu-extension units
  shares one PEX88096 switch card in one slot, filling CPU1 Slot 2, then Slot 4, then the x8 slots), power delivery/connector budgets, actual vs. nameplate PSU draw, and circuit
  capacity against standard 15A/120V limits. When changing GPU/CPU/case line items, re-check
  whether these constraints still hold and update the notes.
- **Passively-cooled datacenter GPUs (Tesla V100 etc.) require dedicated per-card cooling**
  (shroud + fan for PCIe cards; heatsink + ducted high-static-pressure fans for bare SXM2
  modules in gpu-extension) — they have no onboard fan and will thermal-throttle on
  generic case airflow alone. Don't drop these line items when editing a GPU-heavy build.
