# Kühler rechnen mit BOINC auf einer AMD-RDNA4-Karte (Linux)

*English: [README.md](README.md)*

Messungen und kleine Werkzeuge, um BOINC-GPU-Aufgaben auf einer Radeon RX 9000 unter Linux mit niedrigerem Hotspot laufen zu lassen. Dafür wird die Leistungsgrenze gesenkt, ohne Undervolting. Das Repo ist ein laufendes Testprotokoll. Neue Messungen kommen nach [results/](results/).

**Ergebnis** (RX 9060 XT, Moo! Wrapper unter Dauerlast, je Stufe 3 Minuten):

| Grenze | Hotspot Mittel / max | Lüfter | Tempo |
|---|---|---|---|
| 170 W (Standard) | 85,5 / 90 °C | 1800 U/min | 100 % |
| 150 W | 80,2 / 85 °C | 1340 U/min | 98 % |
| **135 W** | **77,2 / 81 °C** | **1180 U/min** | **95 %** |
| 120 W | 74,4 / 78 °C | 820 U/min | 92 % |

Von 135 auf 170 W braucht die Karte 26 % mehr Strom für 5 % mehr Schlüssel.

- Grenze ausprobieren: `echo 135000000 | sudo tee /sys/class/drm/card0/device/hwmon/hwmon*/power1_cap`
- Dauerhaft: [config/gpu-power-limit.service](config/gpu-power-limit.service), setzt die Grenze beim Start und nach dem Aufwachen
- Selbst messen: [scripts/power-sweep.sh](scripts/power-sweep.sh), rechnet einen echten Moo!-Block offline bei mehreren Grenzen

Alle Befehle, der Rückweg und die geplanten Tests stehen in der [englischen README](README.md).

Inoffizielle Notizen, nicht verbunden mit AMD, BOINC, Moo! Wrapper oder distributed.net. Von **Toczler**, mit KI-Unterstützung (Claude). Lizenz: [MIT](LICENSE).
