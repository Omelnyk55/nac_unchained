# 10 — Misc Stuff

Small improvements, each with its own switch. **All of them are off at first**: after the installation nothing has changed until you switch something on. Installation and removal are described in the [main README](../README.md).

The switches are in `/opt/nac-unchained/features/10-misc-stuff/config` on the NAC (`1` = on, `0` = off). After a change:

```sh
sh /opt/nac-unchained/features/10-misc-stuff/feature-apply.sh
```

and reboot the NAC.

## `AA_TRACK_TEXT` — Android Auto track text on an older cluster

Pre-facelift instrument clusters show only the cover for Android Auto music. With this switch they show the title, album, artist and cover:

<img src="images/aa-track-text-508.jpg" width="60%" alt="Android Auto track on the cluster of a Peugeot 508 II: cover, title, album and artist under the label USB">

- The source is called **"USB"** on the cluster: these clusters have no label and no text lines for Android Auto.
- **Leave it off when your cluster already shows "Android Auto" with the text** — there it would only spoil the label.
- How: one byte in `/usr/bin/ExportProtocol`, the table that turns the NAC's source number into the code for the cluster (`0x8f4a`: `14` → `06`). Android Auto keeps its own source and its own data in the NAC.
- Firmware 44.07.33.32 only; on another file nothing is written.
- Tried on one car: Peugeot 508 II SW (2019), with the phone's Bluetooth media audio **off**. Not yet tried with it on.
