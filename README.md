# EPYC Builds

A parts database and build configurations for EPYC-based workstation builds, replacing the original `Dual EPYC.txt` and `GPU EPYC` freeform notes.

## Structure

- `data/parts.json` — the part database. Each part has an `id`, `category`, `specs`, `notes` (corrections/context carried over from the original notes), and one or more `offers` (price, condition, source, URL).
- `builds/*.json` — build definitions. Each references parts by `part_id` and `qty`, plus an optional per-line `note`.
- `scripts/price_build.py` — computes a priced line-item list and total for a build from the parts database.

## Usage

```
python3 scripts/price_build.py builds/dual-epyc.json
python3 scripts/price_build.py builds/gpu-epyc.json
```

## Builds

- **dual-epyc** — dual-socket EPYC 7713 (Milan), 512GB DDR4-3200, 2x Tesla V100. Corrected revision of `gpu-epyc` (fixed nonexistent part numbers, faster RAM, non-consumer display GPU).
- **gpu-epyc** — single-socket EPYC 7742 (Rome), 256GB DDR4-2133, 6x Tesla V100. Earlier design, several choices later revised in `dual-epyc`.

Adding a new build: create `builds/<name>.json` referencing existing `part_id`s (add new parts to `data/parts.json` first if needed), then price it with the script.
