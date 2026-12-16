# NAC UNCHAINED

A set of add-ons ("features") for the **NAC Wave 4** head unit (HW19 and HW21). Probably will be extended to Wave 2 and/or other variations.

The features are installed on the NAC's working file system and survive reboots. Each one installs and uninstalls on its own: any combination, in any order. Factory files are never replaced as a whole. A feature changes only its own line, block or a few bytes, and restores exactly those on removal.

## READ THIS FIRST

The features were tested, and are known to work, **only on a Peugeot 3008 (P84)**. 

**DO NOT TRY TO INSTALL ON WAVE2** - at best, installer will refuse, at worst you may end up with bricked unit. You have been warned. When Wave2 will be supported, I will let you know.

- **Other vehicles were not tested.** Installation on any other car has not been checked, even on one with the same NAC Wave 4 head unit.
- **Operation on other cars is not guaranteed.** A feature may not work there at all, or may work wrongly. Installing on another car is entirely at your own risk.

## Features

| No. | Folder | What it does |
|---|---|---|
| 01 | `01_AA_AutoStart` | Android Auto starts by itself when the phone is plugged in, like CarPlay |
| 02 | `02_Wireless_AA_CarPlay` | Android Auto and CarPlay without a cable, over the NAC's own Wi-Fi hotspot |
| 03 | `03_True_Fullscreen` | Android Auto and CarPlay across the whole 1920×720 screen, no side panels |
| 04 | `04_Cluster_Nav_From_Phone` | the Android Auto map on the instrument cluster, cut from the main screen. Deprecated for now, cause there is much better alternative, the 06 |
| 05 | `05_Speed_And_Touch` | twice the frame rate, instant touch, Android Auto at 60 frames per second |
| 06 | `06_AA_Proxy_Cluster_Map` | the phone's own navigation picture on the instrument cluster. A killer-feature, most sought after 'googlemaps on cluster'. For Cirocco only |
| 07 | `07_Debloating` | less CPU load: five engineering diagnostics services do not start |
| 08 | `08_Rear_Camera_Tweaks` | the rear camera on the whole wide screen, sharper, 25 frames per second |
| 09 | `09_Themes_Menus` | themes 3 and 5 swapped; new themes 7 SAPPHIRE and 8 CASHMERE (adapted from DS) |
| 10 | `10_CarPlay_Cluster_Info` | the CarPlay track title, album and artist on the instrument cluster |
| 11 | `11_CarPlay_Map_Drag` | CarPlay maps can be dragged with one finger (about 300 ms lag on the car where it was tried) |
| 12 | `12_CarPlay_Cover` | the CarPlay album cover of the current track on the cluster (use with 10) and on the Music screen |

- **04 and 06 are alternatives:** both put a map on the instrument cluster, so they are never installed together.
- **06 asks for the cluster type during installation:** CIROCCO or Visteon.
- **10 and 12 go together:** 10 puts the text on the cluster, 12 the cover. 12 also stops the Music screen from keeping an old cover. Each patches only its own bytes, so they install in any order, also next to 03 (11 and 03 patch different places of the same `libCarPlayAL`).
- **10, 11 and 12 were tried on one car only** (Peugeot 3008 GT 2021, 44.07.33.32, iPhone with iOS 26). Each module README says what was checked and what was not.

## Requirements

- NAC Wave 4 with firmware **44.07.33.32**. Other firmware versions were not tested; the installers may refuse them.
- A root shell on the NAC. You all know how to get one, so we'll not cover it here ;)
- A way to copy files to the NAC: FTP, a USB stick, etc.

## Installation

1. Copy the **whole** project folder to the NAC as `/var/temp/NAC_UNCHAINED`. A single feature folder will not install without the `_framework` folder next to it.
2. Open a shell on the NAC and go to that folder:
   ```
   cd /var/temp/NAC_UNCHAINED
   ```
3. Run the dialog:
   ```
   sh install-all.sh
   ```
   - It lists all features and shows which ones are already installed.
   - Enter numbers (`2 5`) or `all`; Enter alone exits.
   - It asks `y` before installing, and asks once about a reboot at the end.

Without questions, by numbers:
```
sh install-all.sh 01 03
```

One feature on its own:
```
sh 02_Wireless_AA_CarPlay/install.sh
```

Always run the scripts as `sh <script>`: a USB stick on the NAC is mounted without execute permission.

## Uninstallation

```
sh uninstall-all.sh
```
- The dialog lists the installed features and asks which ones to remove.
- By numbers, without questions: `sh uninstall-all.sh 03`. One feature on its own: `sh 03_True_Fullscreen/uninstall.sh`.
- After the reboot you can check that a feature left nothing behind: `sh 07_Debloating/check-clean.sh` (read-only; present in features 02 and 04–12).
- When the last feature is removed, the shared part (`nac-unchained.service`) goes with it.
- Backup copies of factory files in `/opt/nac-unchained/backup` are kept on purpose.

## Where things live on the NAC

```
/opt/nac-unchained/
├── boot-apply.sh        ← applies the installed features at every boot
├── preload-sync.sh      ← the shared LD_PRELOAD list for factory services
├── backup/<feature>/    ← factory files as the feature first found them
└── features/<feature>/  ← the feature's files and its config
/etc/systemd/system/nac-unchained.service
```

**To switch a feature off without removing it,** create a file named `DISABLED` in its folder under `/opt/nac-unchained/features/`. Delete the file to switch it back on.

## KNOWN ISSUES

- **06:** CarPlay still needs some love (hate it) — really laggy stuff.
- **06:** No wireless AA/CP dongles for you (so far)!
- **08:** does not show full screen for CityPark.

## Important

- **LF line endings only.** Scripts, udev rules and systemd units must have LF line endings. `.gitattributes` turns off line-ending conversion in Git. The installers also strip CR on the NAC.
- **Use at your own risk.** The features were tested on a bench and in a car with firmware 44.07.33.32. There is no warranty (see the licence).
- **Do not mix features of different authors!** E.g. If you want to install fullscreen feature from one author and cluster map from here - don't do it, no way to predict how that will work together.

## Licence

[PolyForm Noncommercial 1.0.0](LICENSE): noncommercial use only — personal needs, study, hobby.

**Commercial use is prohibited.** This includes:
- selling;
- installing for payment;
- use in paid products or services.

Some files in `payload` (QML, theme images) are modified copies of the NAC's factory files. Rights to the factory material belong to their owners and are not covered by this licence.
