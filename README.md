# EPYC Builds

[![GitHub Repo](https://img.shields.io/badge/GitHub-epyc--builds-blue?logo=github)](https://github.com/Person-26/epyc-builds)

A parts database and build configurations for EPYC-based workstation builds, replacing the original `Dual EPYC.txt` and `GPU EPYC` freeform notes.

Scope: used/workstation-tier parts only, sized for a total build cost of roughly $10k or less. Datacenter-class accelerators (Nvidia A100/H100, AMD Instinct MI210/MI250X/MI300X) were considered and excluded — they're new-market enterprise gear priced from ~$4k to $33k+ per card, well outside a personal workstation budget.

**Pricing methodology note (Sept 2026):** an early single-listing price for the EPYC 7763 was off by ~2.6x, which prompted a full multi-source verification pass across every part in the database. Several other entries turned out to be wrong in both directions — some understated (DDR4-3200 RAM was $15-38/stick vs. a real $125-320; EPYC 7713 was $460 vs. a real $850-1350; AMD MI50 was $270-380 vs. a real $540-660), some overstated (Tesla V100 16GB was $320-420 vs. a real $230-390; the Cooler Master PSU was $236 vs. a real ~$300-310). All `offers` prices now reflect the corrected, multi-source-triangulated figures, both build totals shifted materially as a result (see Builds below), and single-listing prices are treated as unreliable going forward. See `notes` on individual parts for what changed and why.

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

- **dual-epyc** ($5,691.19, up from $3,191.29 after price corrections) — dual-socket EPYC 7763 (Milan), 512GB DDR4-3200, 2x Tesla V100. Intent: maximize CPU compute value for heavy multi-threaded workloads, with GPU as a secondary role. The CPU is 64c/128t per socket rather than the cheaper-$/core 7452 not because of a vague "infra cost" hand-wave, but because the H11DSI is fixed at 2 sockets: 2x7452 caps out at 64 total cores no matter how cheap it is per-core, while 128 cores at this socket count needs a 7713/7763-class chip — matching 128 cores with 7452-class chips would require an entire second board/case/PSU. Since the intent is to maximize total compute on this fixed platform, capacity wins over $/core here.
  - **Standing purchase-time rule (7713 vs. 7763):** these two are the same core count (64c/128t) and use the *same* cooler — the ARCTIC 4U-M is officially rated by ARCTIC for up to 350W, comfortably covering the 7763's 280W (an earlier "~225W rating, needs the Noctua for the 7763" claim was checked against ARCTIC's own spec page and was wrong). With cooler cost no longer a factor, the choice is a pure price comparison: buy whichever is cheaper. At the Sept 2026 verified low ends both price at $850 — a tie — and since the 7763 has a higher base clock (2.45GHz vs. 2.0GHz) for the same price, it wins the tie and is the current default. Re-check both live prices at purchase time and swap back to the 7713 if it's ever strictly cheaper.
  - **Integration review** (checked against the Supermicro manual and PSU/GPU spec sheets, see the build file's `integration_notes`): the H11DSI's PCIe slot budget is *exactly* full — 5 physical slots total, and 2x dual-slot V100 (4 slot-widths) + the single-slot Quadro P1000 (1 slot-width) use every one of them. That's why WiFi is a USB adapter (`wifi-usb-mt7921`) rather than the PCIe `wifi-gigabyte-gc-wifi7` — there's no slot left for a card, and there's no room to add any other PCIe card later without removing something first. Power delivery checked out fine despite the PSU having only 2 EPS connectors (exactly enough for the 2 CPU sockets) — the V100s draw through 4 of the PSU's 5 spare PCIe 6+2pin connectors instead, confirmed against NVIDIA's own V100 product brief. Circuit capacity is tighter than it looks: ~1250-1320W estimated peak draw is comfortably under the 1600W PSU, but close to a standard 15A/120V circuit's ~1440W continuous rating — fine on a dedicated circuit, but a 20A/240V circuit is the safer choice for sustained full-load jobs.
  - **GPU cooling was missing**: the Tesla V100 PCIe has no onboard fan — it's a passively-cooled card designed for server-chassis-grade forced airflow, and it will thermal-throttle in a tower case cooled only by general case fans. Added `fan-shroud-tesla-v100-40mm` (qty 2, one per V100): a 3D-printed shroud + 40mm blower that bolts directly onto each card's heatsink. The case's 6 general-purpose fans (1x120mm + 5x140mm) handle overall case airflow and CPU cooler intake, which is a separate job from GPU spot-cooling.
- **gpu-epyc** ($4,189.99, down from $5,139.61 originally) — single-socket EPYC 7452 (Rome, must be an **unlocked** unit — the cheap $92-120 Dell-locked units won't boot on this generic board), 256GB DDR4-3200, 6x Tesla V100, riser-mounted in an open-air chassis (`case-openframe-6gpu`). Intent: maximize GPU throughput/VRAM; CPU and RAM only need to keep the GPUs fed. CPU downsized from the 7742 since 32 cores is plenty to feed 6 GPUs. The RAM swap (DDR4-2133 kit → DDR4-3200 sticks) that looked like a clear win before price correction is now roughly cost-neutral at best-case pricing ($1000 vs. $981.32) — kept for the free speed bump, but the DDR4-2133 kit is the safer known-quantity price if sourcing 8 matched DDR4-3200 sticks near their low end proves difficult.
  - **Case corrected**: the Phanteks Enthoo Pro 2 (used in dual-epyc) never actually fit this build — the ROMED8-2T has only 7 physical PCIe slots, and 6 dual-slot V100s need 12 slot-widths, so the GPUs must be relocated off the board via risers regardless of case; the Phanteks's GPU support is a single vertical mount, not a 6-card layout. Swapped to an open-air riser-mounted chassis built for exactly this.
  - **Two remaining manual-assembly steps** (see the build file's `integration_notes`): the two Dell 1100W PSUs need manual power-on synchronization (add2psu board or a paperclip-in-24-pin trick) since they're not natively paired; and power draw, rechecked. The earlier ~2200W figure was the PSUs' combined nameplate capacity, not actual draw — real estimated peak load is ~1823W. Split correctly across the two PSUs (4 GPUs on one at ~1000W/91%, the CPU/board/drives/RAM plus the other 2 GPUs on the second at ~823W/75% — not a naive 3-and-3 split, which loads one PSU to ~97.5%), this fits on two *separate standard* 15A/120V circuits, no 20A/240V line required — but the two PSUs must actually be on different breakers, which two outlets in the same room don't guarantee.
  - **GPU cooling was missing and misdiagnosed**: same passive-V100 problem as dual-epyc, but worse here since the open frame has no case-level airflow duct at all. The earlier note calling the general-purpose ARCTIC fans a "direct GPU/case airflow" fix was wrong — ambient fans nearby don't create the directed static pressure these cards' fin channels need. Added `fan-shroud-tesla-v100-40mm` (qty 6, one per V100).

### Alternative parts on hand (not wired into either build by default)

- **CPU**: `epyc-7763` (280W, higher clock, $850-1500 — needs `cooler-noctua-nh-u12s-sp3`), `epyc-7452` ($145-440, unlocked units only) / `epyc-7443` ($255-290, cheaper, lower-core)
- **RAM**: `ram-ddr4-2933-32gb` ($180-270/stick, mid price/speed point)
- **Cooling**: `cooler-noctua-nh-u12s-sp3` (required for 280W CPUs like the 7763/7773X)
- **Compute GPU**: `gpu-compute-tesla-v100-32gb` (2x VRAM, $618-719), `gpu-compute-rtx-3090` (consumer, $1050-1680 — confirmed still priced *above* used V100 32GB as of Sept 2026, so it's not actually the cheaper option)
- **PSU**: `psu-evga-supernova-1600-p2` (single 1600W unit vs. the dual Dell 1100W setup — check total draw before swapping in for the 6-GPU build)
- **Network**: `nic-intel-x540-t2` (10GbE, dual RJ-45, $70 for clone/compatible cards, ~$75-80 for genuine Intel)
- **Thermal paste**: `thermal-paste-noctua-nt-h2`
- **Cabling**: `cable-molex-to-sata-power` (fallback if a PSU breakout board doesn't already include a SATA power cable)
- **More Tesla GPUs**: `gpu-compute-tesla-p100-16gb` (cheap FP64, $80-220 used), `gpu-compute-tesla-t4-16gb` (low-power inference, $425-700 used), `gpu-compute-tesla-k80-24gb` (very cheap, $60-110 used, but listed for reference only — Kepler is dropped from CUDA 12, not recommended)
- **AMD Instinct (HPC) GPUs**: `gpu-compute-amd-mi50-32gb` ($540-660 used), `gpu-compute-amd-mi100-32gb` ($999-1330 used) — standard PCIe cards, drop into the H11DSI/ROMED8-2T like the Tesla cards, but run **ROCm, not CUDA** (separate driver/container stack from the Nvidia cards).

Adding a new build: create `builds/<name>.json` referencing existing `part_id`s (add new parts to `data/parts.json` first if needed), then price it with the script.
