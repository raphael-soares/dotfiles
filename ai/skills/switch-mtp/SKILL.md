---
name: switch-mtp
description: >
  Operate the Nintendo Switch with CFW (Atmosphere + Hekate, clean install) over the DBI MTP from Linux/KDE:
  install a game (NSP/NSZ/XCI/XCZ), list and download files from the card, back up saves
  and screenshots, and deep-dive homebrew crashes (Atmosphere crash_reports, Ship of
  Harkinian log, corrupted save). Use when the user mentions the Switch, MTP, DBI,
  installing a game on the Switch, viewing SD card files, saves, or an SoH / 2Ship crash.
---

# Switch over MTP (DBI + KIO)

This user's console: Switch Lite (Mariko, picofly), clean install without a pack:
Hekate 6.5.5, Atmosphere 1.12.2 + Horizon OC 2.6.1, sys-patch, Ultrahand, file-based
emuMMC (`emuMMC/SD00`, FW 20.1.1, created from scratch in 2026-11). Sphaira is the
homebrew menu (replaces the root `hbmenu.nro`) and DBI is the title manager.

Boot through Hekate: `emuMMC` (with Horizon OC), `emuMMC safe` (no OC, to isolate
a problem) and `ORIGINAL` (stock sysMMC). Nothing online: `atmosphere/hosts/emummc.txt`
blocks `*nintendo*`.

DBI, RetroArch, SoH and 2Ship need full memory. Launched from the album (applet mode) they
crash with `2168-0002` in `hbloader`/`010000000000100d`. Open them through the forwarder on the home
screen (Sphaira > item > Install Forwarder) or by holding R while opening a game.

## How it works here

Turn the console on, open DBI, choose `Run MTP responder`. Linux mounts nothing: KDE
speaks MTP through the KIO worker `/usr/lib64/qt6/plugins/kf6/kio/mtp.so`, and everything goes through
`kioclient` with the `mtp:/` URL.

- `gvfs-mtp` is **not** used on this system and does not need to be installed. If `gio mount -li`
  does not show the Switch, that says nothing.
- `kio-fuse` **refuses** MTP (`SchemeNotSupported`). There is no POSIX path to the card.
  A tool that needs a real file (`7z`, `unzip`, `md5sum`, `jq`) requires downloading first.
- One MTP session at a time. Run commands in series. Chaining/nesting `kioclient`
  calls in a pipeline has hung DBI for minutes.

Check that everything is up:

```bash
lsusb | grep 057e:201d          # "Nintendo Co., Ltd DBI" = responder active
kioclient ls mtp:/              # -> "DBI MTP Responder"
```

The helpers live in `skill://switch-mtp/helpers.sh`:

```bash
source .omp/skills/switch-mtp/helpers.sh
sdconn                          # USB + storages
sdls switch/soh_debug           # list
sdtree switch 2                 # tree with depth
sdcat config/sys-patch/log.ini # read text
sdget switch/soh_debug/logs /tmp/           # download
sdput ./switch ""                           # upload to the card root
sdsize switch/soh_debug/soh.nro             # bytes
sdverify ./local/soh.nro switch/soh_debug/soh.nro   # compare by md5
sdinstall game.nsp                          # install on the card
sdinstall game.nsp nand                     # install on internal memory
sdtitles                                    # installed titles
sdlogs /tmp/switch-logs                     # pull all crash logs
```

## The 8 DBI storages

| Storage | Used for |
|---|---|
| `1: SD Card` | the whole card. Almost everything lives here |
| `2: Nand USER` | USER partition of the NAND (`save`, `Contents`, `Album`) |
| `3: Nand SYSTEM` | **do not write**. Easy brick |
| `4: Installed games` | installed titles; can be downloaded back as NSP. Has `InstalledApplications.csv` |
| `5: SD Card install` | virtual install folder: copying an NSP here installs it on the card |
| `6: NAND install` | same, installing on internal memory |
| `7: Saves` | per-game saves, in `Installed games` and `Uninstalled games` |
| `8: Album` | screenshots and videos |

## Raw commands

```bash
SD="mtp:/DBI MTP Responder/1: SD Card"
kioclient ls    "$SD/switch"
kioclient stat  "$SD/switch/soh_debug/soh.nro"       # SIZE, FILE_TYPE
kioclient cat   "$SD/config/sys-patch/log.ini"
kioclient copy  "$SD/file" /tmp/                     # download
kioclient copy  ./folder "$SD/destination/"          # upload, recursive
kioclient mkdir "$SD/new"
kioclient remove "$SD/folder"                        # deletes a full folder, no prompt
```

Details that cost time if ignored:

- The whole URL goes in quotes. The `1: ` in the storage name is part of the path.
- Overwriting requires `--overwrite`, otherwise `A file named ... already exists`.
- `remove` deletes a folder with contents inside and does not ask for confirmation. No trash.
- Modification date arrives as `Dec 31 1969` on everything. Never compare by date:
  compare `SIZE` and, when it matters, the md5 of the downloaded file (`sdverify`).
- Speed measured on this console: read 37 MB/s (4.06 GB in 110 s), write 17 MB/s
  (51 MB in 3.0 s). Copying the 4 GB HD pack takes about 4 minutes. For many
  gigabytes, a card reader on the PC wins by far.

## Installing a title

```bash
kioclient copy game.nsp "mtp:/DBI MTP Responder/5: SD Card install/"
```

Accepts NSP, NSZ, XCI, XCZ and MSP. The folder is virtual: the file does not "stay" there, it is
consumed by the DBI installer, which shows progress on the console screen.

Check afterwards, always through the title list, never through the command status:

```bash
sdtitles     # or: kioclient cat "mtp:/DBI MTP Responder/4: Installed games/InstalledApplications.csv"
```

Error `Could not write to file <name>.nsp` means an invalid or corrupted file,
rejected by the installer (tested on purpose with a fake NSP: nothing was installed).
It is not a wrong path.

## Deep dive into a homebrew crash

Full map of where evidence lives, with what each place gives:

| Path | Contents |
|---|---|
| `atmosphere/crash_reports/<unixts>_<titleid>.log` | Atmosphere report: `Result`, exception type, registers, stack of all threads |
| `atmosphere/crash_reports/<unixts>_<titleid>.jpg` | framebuffer at the moment. For homebrew it is black, useless |
| `atmosphere/crash_reports/dumps/` | binary dumps |
| `atmosphere/fatal_reports/` | system fatal error screen (rarer than crash_report) |
| `atmosphere/erpt_reports/` | Nintendo's own reports, hundreds of UUIDs. Noise, ignore |
| `switch/soh_debug/logs/Ship of Harkinian.log` | SoH log, with source file and line. **The best source** |
| `switch/2ship/logs/` | same scheme for Majora's Mask (2Ship) |
| `switch/soh_debug/Save/` | `file1.sav`, `global.sav` and, after an interrupted write, `file1.temp` |
| `switch/DBI/logs/` | DBI log (usually empty) |

Useful title ids: `01743b480fde0000` = OoT forwarder (SoH), `01e6f9ce66d50000` = Majora's Mask,
`05446530aca7e000` = sphaira. Homebrew run through a forwarder shows as
`Process Name: Forwarder`; run through sphaira, as `Application` with the sphaira id.

### Crash report triage

The binary is loaded with ASLR, so an absolute address changes on every boot and two
reports of the same bug look different. Normalize by the delta from the PC:

```bash
for f in *.log; do
  pc=$(awk '/Crashed Thread Info/,/Stack Trace/' "$f" | awk '/PC:/{print $2; exit}')
  printf "%s  " "$f"
  awk '/Crashed Thread Info/,/Stack Dump/' "$f" | awk '/ReturnAddress/{print $2}' |
    while read -r r; do printf "%+d " $(( 0x$r ? 0x$r - 0x$pc : 0 )); done
  echo
done
```

Equal deltas = same bug, same code path, even if the absolute addresses do not
match. Also read:

- `Result: 0x2A8 (2168-0001)` is the generic crash reported by creport; `0x4A8 (2168-0002)`
  shows up in Data Aborts.
- `Type: Data Abort` with `Fault Address: 0000000000000000` is a null pointer.
  `Instruction Abort` is a jump to a non-executable address, typical of `std::terminate`
  after an uncaught C++ exception in a thread.
- If the `Module Info` block lists the module (`Name: soh`), the report already comes symbolized
  as `soh + 0x276f4ec`, and offsets can be compared between reports directly.

### SoH log: where it stops and what that says

Sequence of a healthy boot:

```
OTRGlobals.cpp:820  Starting Ship of Harkinian version ...
ArchiveManager.cpp  Reading archive / Adding Archive   (one per mod in mods/)
SDLAudioPlayer.cpp  SDL Audio initialized
SaveManager.cpp:500 Init Meta - fileNum: 0             (reads each save for the file menu)
z_play_otr.cpp:62   Scene Init - sceneNum: ...         (entered the game)
```

Where the log stops growing is the crash point. Stopping at `Init Meta` means dying
while reading the save, before any scene.

Saving shows up as a pair: `SaveManager.cpp:1132 Save File` followed by
`SaveManager.cpp:1206 Save File Finish`. **`Save File` without the matching `Finish` is an
interrupted write**, and probably left a corrupted save. The shop saves on every purchase,
so it is the place most likely to catch the console mid-write.

### Corrupted SoH save: signature and recovery

SoH writes a complete `fileN.temp` and then copies it to `fileN.sav`. If the copy is
interrupted, a valid `.temp` and a cut `.sav` remain. How to confirm:

```bash
sdget switch/soh_debug/Save /tmp/save/
jq -e . /tmp/save/file1.sav   || echo "sav invalid"
jq -e . /tmp/save/file1.temp  && echo "temp valid"
head -c $(stat -c %s /tmp/save/file1.sav) /tmp/save/file1.temp | cmp -s - /tmp/save/file1.sav \
  && echo "sav is an exact prefix of temp: write was cut"
```

A cut at a multiple of 4096 confirms interruption mid-write, not scrambled data.
Recovery: keep a copy of both on the PC, then upload the `.temp` as `.sav`.

Does SoH open an invalid save? No: it dies at `Init Meta`, a few seconds after the
logo, with no message on screen.

## This console's card

```
/switch          homebrew apps (DBI, sphaira, soh_debug, 2ship, retroarch_switch.nro, ...)
/retroarch       RetroArch cores and assets (full pack, 1.22.2)
/atmosphere      CFW: contents (sysmodules), kips/hoc.kip, hosts, crash_reports
/bootloader      hekate: hekate_ipl.ini, payloads (fusee, Lockpick_RCM, TegraExplorer, picofly_toolbox)
/config          homebrew config (horizon-oc, sys-patch, ultrahand, ...)
/emuMMC          virtual NAND of the emuMMC
```

Sysmodules with `boot2.flag` (start at boot): sys-patch `420000000000000B`, Horizon OC
`00FF0000636C6BFF`, nx-ovlloader `420000000007E51A`. switch-frame-tap (`0100000000000C21`)
and SaltyNX (`0000000000534C56`) stay installed without the flag, off on purpose.
Console does not boot after enabling one of them: delete the `boot2.flag` through Hekate UMS.

Ship of Harkinian lives in `switch/soh_debug` (`.o2r` files, mods in `mods/`, saves in
`Save/`), and Majora's Mask in `switch/2ship`. The two coexist. The forwarder on the home
screen points to `soh_debug`, never to `soh`. Source packages on the PC:
`~/Games/Switch/SD/`.

## Do not

- Write to `3: Nand SYSTEM`, or touch `PRF2SAFE.RCV` and anything with
  `prodinfo` in the name.
- Delete a folder in `atmosphere/contents` on a hunch: each one is a sysmodule, and removing the
  wrong one leaves the console unable to boot.
- Trust "copied with no error". An install is checked in the title list; a large file
  is checked by size and md5.
- Pull the cable or let the console sleep in the middle of a copy. The MTP session drops and, if it
  was writing, the file is left cut.
