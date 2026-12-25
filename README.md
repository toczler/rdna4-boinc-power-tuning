# Cooler BOINC crunching on an AMD RDNA4 GPU (Linux)

*Deutsch: [README.de.md](README.de.md)*

Measurements and a small toolkit for running BOINC GPU work on a Radeon RX 9000 card under Linux with a lower hotspot temperature, by lowering the power limit instead of undervolting.

This is an ongoing test log. New measurements go into [results/](results/), planned ones are listed under [Next tests](#next-tests).

## Why

Under sustained [Moo! Wrapper](https://moowrap.net/) load (distributed.net RC5-72), an RX 9060 XT runs at its full 170 W and the hotspot (junction) sits at 85–90 °C, clearly warmer than with other projects. RC5-72 is pure integer ALU work, so it keeps every shader busy all the time.

On Linux, the usual tools to fix this (undervolt, clock offset, custom fan curve) need the amdgpu overdrive feature, which is off by default and needs a kernel parameter and a reboot (`amdgpu.ppfeaturemask`). The power limit (`power1_cap`) works without any of that and can be changed at runtime.

## Result

RX 9060 XT, Moo! Wrapper under sustained load, 3 minutes per step ([details and raw data](results/2026-12-25-moo-rx9060xt/)):

| Limit | Hotspot mean / max | Fan | Gkeys/s | Speed |
|---|---|---|---|---|
| 170 W (default) | 85.5 / 90 °C | 1800 rpm | 10.43 | 100 % |
| 150 W | 80.2 / 85 °C | 1340 rpm | 10.18 | 98 % |
| **135 W** | **77.2 / 81 °C** | **1180 rpm** | **9.93** | **95 %** |
| 120 W | 74.4 / 78 °C | 820 rpm | 9.64 | 92 % |

The last watts buy very little: going from 135 to 170 W costs 26 % more power for 5 % more keys. At 135 W the card runs roughly like a high-end laptop GPU, but with a desktop cooler.

## Try a power limit (until the next reboot)

```bash
cat /sys/class/drm/card*/device/device                  # find your card, e.g. 0x7590 = RX 9060 XT
H=$(ls -d /sys/class/drm/card0/device/hwmon/hwmon*)     # adjust card0
cat $H/power1_cap $H/power1_cap_min $H/power1_cap_max   # current, min, max in microwatts
echo 135000000 | sudo tee $H/power1_cap                 # 135 W
```

Watch it with `sensors` (the `junction` line is the hotspot) or `watch -n2 cat $H/temp2_input`.

## Keep it after a reboot

[config/gpu-power-limit.service](config/gpu-power-limit.service) writes the limit at boot and again after suspend or hibernate. Set `DEVICE_ID` and `LIMIT_UW` in the file first.

```bash
sudo install -m644 config/gpu-power-limit.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now gpu-power-limit.service
cat /sys/class/drm/card0/device/hwmon/hwmon*/power1_cap  # should show the new limit
```

The limit applies to every program using the card, so other BOINC projects and games too.

To undo it:

```bash
sudo systemctl disable --now gpu-power-limit.service
sudo rm /etc/systemd/system/gpu-power-limit.service && sudo systemctl daemon-reload
echo 170000000 | sudo tee /sys/class/drm/card0/device/hwmon/hwmon*/power1_cap   # or reboot
```

## Measure your own card

[scripts/power-sweep.sh](scripts/power-sweep.sh) runs a copy of a real Moo! input block offline at several power limits and records hotspot, edge temperature, power, clock, fan, load and keyrate every 2 seconds. It needs Moo! Wrapper set up in BOINC with at least one downloaded task (see [moo-wrapper-rdna4-linux](https://github.com/toczler/moo-wrapper-rdna4-linux)).

```bash
sudo bash scripts/power-sweep.sh ~/power-sweep "170 150 135 120" 180
```

- BOINC's GPU use is switched off once for the whole sweep (CPU tasks keep running) and switched back on at the end. The old power limit is restored too, also after an error or Ctrl+C.
- The dnetc run uses the same OpenCL environment as the BOINC service (read from its systemd settings).
- Nothing is reported to the server. The keys of that block are crunched again later by the real task.
- Output: `samples.csv`, `summary.txt` and one dnetc log per step.

Don't use `dnetc -bench` for this. Each run lasts only a few seconds and reloads the kernel in between, so the card is idle half the time and the temperatures are far too low (first attempt here: 64–81 W on average instead of 162 W).

## Next tests

- [ ] Long-term check at 135 W with real BOINC tasks (hotspot over a whole day, no errors, credits per day)
- [ ] Eternity II GPU and Einstein@Home at 135 W: speed and hotspot compared with 170 W
- [ ] Repeat the sweep in the other order (low to high) and with a cold start, to see how much the order matters
- [ ] Finer steps between 130 and 150 W
- [ ] Moo! RC5-72 OpenCL kernel for RDNA4 in the official [dnetc-client-base](https://github.com/dcti/dnetc-client-base): first measurements show the 1-pipe core already runs at the instruction throughput limit of the card (about 585 instructions per key), so only a few percent seem possible

## Tested setup

- Radeon RX 9060 XT 16 GB (`gfx1200`), default limit 170 W (range 119–182 W), overdrive off
- Debian 13 (trixie), kernel 7.3, BOINC client 8.2.13
- AMD ROCm 7.2.3 OpenCL for the BOINC service only (see [eternity2-boinc-amd-linux](https://github.com/toczler/eternity2-boinc-amd-linux)); Mesa Rusticl works too, just slower
- Moo! Wrapper 1.5 via anonymous platform, dnetc 2.9112-521

## Files

| File | Purpose |
|---|---|
| [scripts/power-sweep.sh](scripts/power-sweep.sh) | measure a card at several power limits under sustained Moo! load |
| [config/gpu-power-limit.service](config/gpu-power-limit.service) | set the power limit at boot and after resume |
| [results/](results/) | measurements, one folder per run, with raw data |

Unofficial notes, not affiliated with AMD, BOINC, Moo! Wrapper or distributed.net. By **Toczler**, with AI assistance (Claude). License: [MIT](LICENSE).
