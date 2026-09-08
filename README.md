# EPYC Builds

A parts database and build configurations for EPYC-based workstation builds, replacing the original `Dual EPYC.txt` and `GPU EPYC` freeform notes.

Scope: used/workstation-tier parts only, sized for a total build cost of roughly $10k or less. Datacenter-class accelerators (Nvidia A100/H100, AMD Instinct MI210/MI250X/MI300X) were considered and excluded — they're new-market enterprise gear priced from ~$4k to $33k+ per card, well outside a personal workstation budget.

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

Each build now carries an `intent` field (its target workload) alongside `description`; `price_build.py` prints both. Cost-effectiveness is judged against each build's own intent, not against the other build.

- **dual-epyc** ($3,191.29) — dual-socket EPYC 7713 (Milan), 512GB DDR4-3200, 2x Tesla V100. Intent: maximize CPU compute value for heavy multi-threaded workloads, with GPU as a secondary role. RAM is already the cheapest $/GB option in the database. The CPU is intentionally kept at the 7713 rather than downsized to the cheaper-$/core 7452: since the intent is CPU compute value, total cores at fixed socket count is what matters, and going wider to chase a better $/core figure would add board/chassis/PSU/networking cost per extra node that a per-core dollar figure ignores.
- **gpu-epyc** ($3,821.29, revised from $5,139.61) — single-socket EPYC 7452 (Rome), 256GB DDR4-3200, 6x Tesla V100. Intent: maximize GPU throughput/VRAM; CPU and RAM only need to keep the GPUs fed. Revised from the original 7742+DDR4-2133 configuration: RAM swapped to DDR4-3200 sticks ($0.47/GB vs $3.83/GB for the old kit, same 256GB capacity, faster) and CPU downsized from the 7742 (64c/128t, $8.58/core) to the 7452 (32c/64t, $2.88/core) since neither RAM speed nor CPU core count bottlenecks GPU throughput here. Also gained a case/fans/NIC/thermal paste it was originally missing — the Phanteks case fits this ATX build too, but verify 6x full-length V100 clearance before buying; `case-openframe-6gpu-mining` is the fallback.

### Alternative parts on hand (not wired into either build by default)

- **CPU**: `epyc-7763` (280W, higher clock — needs `cooler-noctua-nh-u12s-sp3`), `epyc-7452` / `epyc-7443` (cheaper, lower-core)
- **RAM**: `ram-ddr4-2933-32gb` (mid price/speed point)
- **Cooling**: `cooler-noctua-nh-u12s-sp3` (required for 280W CPUs like the 7763/7773X)
- **Compute GPU**: `gpu-compute-tesla-v100-32gb` (2x VRAM), `gpu-compute-rtx-3090` (consumer — currently priced *above* used V100 32GB as of Sept 2026, so it's not actually the cheaper option right now)
- **PSU**: `psu-evga-supernova-1600-p2` (single 1600W unit vs. the dual Dell 1100W setup — check total draw before swapping in for the 6-GPU build)
- **Network**: `nic-intel-x540-t2` (10GbE, dual RJ-45)
- **Thermal paste**: `thermal-paste-noctua-nt-h2`
- **Cabling**: `cable-molex-to-sata-power` (fallback if a PSU breakout board doesn't already include a SATA power cable)
- **More Tesla GPUs**: `gpu-compute-tesla-p100-16gb` (cheap FP64, ~$80-150 used), `gpu-compute-tesla-t4-16gb` (low-power inference, ~$425-700 used), `gpu-compute-tesla-k80-24gb` (very cheap, ~$60-100 used, but listed for reference only — Kepler is dropped from CUDA 12, not recommended)
- **AMD Instinct (HPC) GPUs**: `gpu-compute-amd-mi50-32gb` (~$270-380 used), `gpu-compute-amd-mi100-32gb` (~$1170-1180 used) — standard PCIe cards, drop into the H11DSI/ROMED8-2T like the Tesla cards, but run **ROCm, not CUDA** (separate driver/container stack from the Nvidia cards).

Adding a new build: create `builds/<name>.json` referencing existing `part_id`s (add new parts to `data/parts.json` first if needed), then price it with the script.
