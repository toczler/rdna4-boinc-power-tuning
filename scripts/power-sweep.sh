#!/bin/bash
# Measure an AMD GPU under sustained Moo! Wrapper (RC5-72) load at several power limits:
# hotspot, edge temperature, power, clock, fan speed, load and keyrate.
#
# The load is a copy of a real Moo! input block from the BOINC project directory, crunched offline.
# Nothing is sent to the server; the results of this run are thrown away.
#
# Run as root while BOINC is not using the GPU for a long task you care about:
#   sudo bash power-sweep.sh <output dir> ["170 150 135 120"] [seconds per step, default 180]
# Optional environment: CARD=card0 (default: first card with power1_cap), CORE=1 (dnetc RC5-72 core),
#                       WARMUP=60 (seconds ignored at the start of each step), BOINC_DIR=/var/lib/boinc-client
#
# The script sets BOINC's GPU mode to "never" once for the whole sweep (BOINC keeps running on the CPU)
# and restores the power limit and the GPU mode on exit, also after errors or Ctrl+C.
set -u
OUT=${1:?usage: power-sweep.sh <output dir> [steps in W] [seconds per step]}
STEPS=${2:-"170 150 135 120"}; DURATION=${3:-180}; WARMUP=${WARMUP:-60}; CORE=${CORE:-1}
BOINC_DIR=${BOINC_DIR:-/var/lib/boinc-client}; P=$BOINC_DIR/projects/moowrap.net
RUN_AS=${SUDO_USER:-boinc}

[ "$(id -u)" = 0 ] || { echo "run as root (writes power1_cap)"; exit 1; }
if [ -n "${CARD:-}" ]; then D=/sys/class/drm/$CARD/device; else
  D=$(for d in /sys/class/drm/card*/device; do ls $d/hwmon/hwmon*/power1_cap >/dev/null 2>&1 && { echo $d; break; }; done); fi
H=$(ls -d $D/hwmon/hwmon* 2>/dev/null | head -1)
[ -w "$H/power1_cap" ] || { echo "no writable power1_cap under $D"; exit 1; }
IN=$(ls $P/dnetc_r72_* 2>/dev/null | head -1); BIN=$(ls $P/dnetc*-opencl 2>/dev/null | head -1)
[ -n "$IN" ] && [ -n "$BIN" ] || { echo "need a downloaded Moo! task and the dnetc OpenCL binary in $P"; exit 1; }
for s in $STEPS; do
  [ $((s*1000000)) -ge $(cat $H/power1_cap_min) ] && [ $((s*1000000)) -le $(cat $H/power1_cap_max) ] \
    || { echo "$s W is outside $(( $(cat $H/power1_cap_min)/1000000 ))-$(( $(cat $H/power1_cap_max)/1000000 )) W"; exit 1; }
done

# Use the same OpenCL environment as the BOINC service (e.g. ROCm or Rusticl settings from systemd drop-ins).
ENVV=$(systemctl show boinc-client -p Environment --value 2>/dev/null | tr ' ' '\n' | grep -E '^(RUSTICL_|LD_LIBRARY_PATH=|ROCR_|HIP_|OCL_ICD_|GPU_)' | tr '\n' ' ')

mkdir -p "$OUT/run"; cp "$BIN" "$OUT/run/dnetc"
printf '[buffers]\nbuffer-file-basename=in\noutput-file-basename=out\ncheckpoint-filename=chkpoint\n[misc]\nrun-work-limit=-1\n[display]\nprogress-indicator=off\ndetached=no\n[networking]\ndisabled=yes\n[logging]\nlog-file-type="no limit"\nlog-file=stderr.txt\n[rc5-72]\ncore=%s\n' "$CORE" >"$OUT/run/dnetc.ini"
chown -R "$RUN_AS": "$OUT"

CAP_OLD=$(cat $H/power1_cap)
MODE_OLD=$(boinccmd --get_cc_status | awk '/GPU status/{g=1} g&&/perm mode/{print $3; exit}')
restore(){
  [ -n "${SP:-}" ] && kill $SP 2>/dev/null
  pkill -u "$RUN_AS" -f "^./dnetc -ini dnetc.ini" 2>/dev/null
  echo $CAP_OLD >$H/power1_cap; boinccmd --set_gpu_mode ${MODE_OLD:-always}
  echo "restored: $(( $(cat $H/power1_cap)/1000000 )) W, BOINC GPU mode ${MODE_OLD:-always}"
}
trap restore EXIT

sample(){ while :; do printf '%s;%s;%s;%s;%s;%s;%s;%s\n' "$(date +%s)" "$1" \
  $(( $(cat $H/temp2_input)/1000 )) $(( $(cat $H/temp1_input)/1000 )) $(( $(cat $H/power1_average 2>/dev/null || cat $H/power1_input)/1000000 )) \
  "$(sed -nE 's/^[0-9A-Z]+: ([0-9]+)Mhz.*\*.*/\1/p' $D/pp_dpm_sclk)" "$(cat $H/fan1_input 2>/dev/null)" "$(cat $D/gpu_busy_percent)"
  sleep 2; done >>"$OUT/samples.csv"; }

echo "unix_time;limit_w;hotspot_c;edge_c;power_w;sclk_mhz;fan_rpm;gpu_busy_pct" >"$OUT/samples.csv"
boinccmd --set_gpu_mode never; sleep 20
echo "== $(cat $D/device) core $CORE, $DURATION s per step, evaluated after $WARMUP s, input $(basename $IN)" | tee "$OUT/summary.txt"
for w in $STEPS; do
  echo $((w*1000000)) >$H/power1_cap
  ( cd "$OUT/run" && rm -f in.r72 out.r72 chkpoint stderr.txt && cp "$IN" in.r72 && chown "$RUN_AS": in.r72 )
  start=$(date +%s); sample "$w" & SP=$!
  sudo -u "$RUN_AS" -g render env $ENVV bash -c 'cd "$1" && exec timeout '"$DURATION"' ./dnetc -ini dnetc.ini -runoffline -multiok=1 </dev/null >/dev/null 2>&1' _ "$OUT/run"
  kill $SP; wait $SP 2>/dev/null; SP=
  cp "$OUT/run/stderr.txt" "$OUT/dnetc-$w.log" 2>/dev/null
  python3 -I - "$OUT/samples.csv" "$w" "$((start+WARMUP))" "$OUT/dnetc-$w.log" <<'PY' | tee -a "$OUT/summary.txt"
import sys, re, statistics as st
f, w, t0, log = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
z = [l.strip().split(';') for l in open(f) if l.split(';')[1:2] == [w] and int(l.split(';')[0]) >= t0]
col = lambda i: [int(x[i]) for x in z if len(x) > i and x[i].isdigit()] or [0]
try: txt = open(log, errors='replace').read()
except OSError: txt = ''
# one "[n,nnn,nnn keys/s]" line per finished packet; skip the first (cold) packet
r = [float(x.replace(',', '')) / 1e9 for x in re.findall(r'\[([0-9,]+) keys/s', txt)]
r = r[1:] or r or [0]
print(f"{w} W: hotspot mean {st.mean(col(2)):.1f} / max {max(col(2))} C, edge {st.mean(col(3)):.0f} C, "
      f"{st.mean(col(4)):.0f} W, {st.mean(col(5)):.0f} MHz, fan {st.mean(col(6)):.0f} rpm, "
      f"load {st.mean(col(7)):.0f} %, {st.median(r):.2f} Gkeys/s ({len(r)} packets)")
PY
  sleep 5
done
