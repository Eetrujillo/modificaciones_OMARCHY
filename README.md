# modificaciones_OMARCHY

Customizations for Omarchy that survive `omarchy update`.

## Contents

| Path | What it is |
| --- | --- |
| `plugins/trujillo.capsule/` | "Capsule dark" bar widget: the four system states (Bluetooth, network, audio, battery) in one dark glass capsule, each opening a continuous glass sheet. QML plugin for the Omarchy shell. |
| `plugins/trujillo.tray/` | Built-in tray widget copied and restyled (glass pill behind the chevron); same behaviour, including the expanded tray drawer. |
| `plugins/trujillo.keyboard/` | Built-in keyboard-layout widget copied and restyled (glass pill around the layout label); click still cycles layouts and input methods. |
| `plugins/trujillo.gentle/` | Gentle Shell launcher restyled in the same glass pill. |
| `plugins/trujillo.monitor/` | Clone of the built-in display panel (`omarchy plugin clone omarchy.monitor`) with its bar button restyled; all display/brightness/text-size functions unchanged. |
| `plugins/trujillo.osd/` | Clone of the built-in OSD (`omarchy plugin clone omarchy.osd`) restyled as the "Arco anular" direction: 152 px glass disc with a progress arc, icon and value centred, label below; media (no progress) is a 56 px glass pill. Same IPC (`omarchy osd`) and payload fields. |
| `install.sh` | Idempotent installer: copies the plugin into `~/.config/omarchy/plugins/`, enables it, puts it at the end of the bar's right section and removes the four native widgets it replaces, installs the post-update hook, restarts the shell. |
| `hooks/post-update.d/50-capsule.sh` | Omarchy post-update hook: runs `install.sh --hook` after every `omarchy update`. |
| `design/barra-estado-oscura/` | Design boards and tokens for the capsule direction (`04-capsula-continua.html` is the chosen one). |

## Install

```bash
git clone git@github.com:Eetrujillo/modificaciones_OMARCHY.git ~/Projects/modificaciones_OMARCHY
~/Projects/modificaciones_OMARCHY/install.sh
```

Options: `--no-hook` (skip installing the post-update hook), `--no-restart`
(do not restart the shell), `--quiet`.

The shell restarts because Quickshell caches component modules until restart;
the bar blinks for a moment.

## What it writes outside the repo

- `~/.config/omarchy/plugins/trujillo.capsule/` (copied plugin files)
- `~/.config/omarchy/hooks/post-update.d/50-capsule.sh` (the hook)
- `~/.config/omarchy/shell.json` (`bar.layout.right`: the five `trujillo.*`
  widgets in capsule order `trujillo.tray`, `trujillo.keyboard`,
  `trujillo.gentle`, `trujillo.monitor`, `trujillo.capsule`; the replaced
  `omarchy.bluetooth`, `omarchy.network`, `omarchy.audio`, `omarchy.power`,
  `omarchy.tray`, `omarchy.keyboard-layout`, `omarchy.monitor` and the dropped
  `omarchy.agents` removed). The previous file is kept as
  `shell.json.capsule.bak`.
- `omarchy.agents` is disabled (`omarchy plugin disable omarchy.agents`).

The hook expects the repo at `~/Projects/modificaciones_OMARCHY`; set
`OMARCHY_CAPSULE_REPO` if it lives elsewhere.

## Uninstall

```bash
rm -f ~/.config/omarchy/hooks/post-update.d/50-capsule.sh
omarchy plugin disable trujillo.capsule
rm -rf ~/.config/omarchy/plugins/trujillo.capsule
# then restore the bar from shell.json.capsule.bak, or:
omarchy bar put omarchy.bluetooth right
omarchy bar put omarchy.network right
omarchy bar put omarchy.audio right
omarchy bar put omarchy.power right
```
