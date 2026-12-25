# 2026-12-25: Moo! Wrapper on an RX 9060 XT, power limit sweep

- Card: Radeon RX 9060 XT 16 GB (`gfx1200`, PCI ID 0x7590), default power limit 170 W (range 119–182 W), stock fan curve, overdrive off
- Driver: AMD ROCm 7.2.3 OpenCL, kernel 7.3, Debian 13 (room temperature not recorded)
- Load: dnetc 2.9112-521, RC5-72 core 1 (CL 1-pipe), one real Moo! input block, offline
- Each step 180 s, first 60 s ignored; keyrate = median of the per-packet rates (first packet skipped)
- Raw data: [samples.csv](samples.csv) (every 2 s)

| Limit | Hotspot mean / max | Edge | Power | Clock | Fan | Gkeys/s | Speed |
|---|---|---|---|---|---|---|---|
| 170 W | 85.5 / 90 °C | 51 °C | 162 W | 3100 MHz | 1800 rpm | 10.43 | 100 % |
| 150 W | 80.2 / 85 °C | 51 °C | 142 W | 2950 MHz | 1340 rpm | 10.18 | 98 % |
| 135 W | 77.2 / 81 °C | 51 °C | 128 W | 2870 MHz | 1180 rpm | 9.93 | 95 % |
| 120 W | 74.4 / 78 °C | 52 °C | 113 W | 2770 MHz | 820 rpm | 9.64 | 92 % |

The steps ran from high to low, one right after the other. The 60 s warm-up lets the hotspot settle, but the edge
temperature (case air) barely moved, so the lower steps may look a little warmer than from a cold start.

Choice: 135 W. 8 °C less hotspot and a third less fan speed for 5 % fewer keys.

Core comparison (short `dnetc -bench`, 170 W, all 32/32 in `-test`): core 0 4.31, core 1 9.83, core 2 9.70, core 3 9.85 Gkeys/s.
Cores 1 and 3 are within noise of each other.

Repeat check with `scripts/power-sweep.sh` (135 W, 75 s, warm-up 30 s): hotspot mean 76.7 / max 80 °C, 130 W, 2930 MHz, fan 1120 rpm, 9.79 Gkeys/s.
