# ClickWheel

A nostalgic now playing widget for [Omarchy](https://omarchy.org). It works with nearly any media player, local or cloud, that supports MPRIS, the standard Linux media controls. Set it anywhere on your desktop, or pocket it in the bar.

**[See it and try the click wheel at clickwheel.rystedtadvisory.com](https://clickwheel.rystedtadvisory.com/)** · [FAQ](https://clickwheel.rystedtadvisory.com/#faq) · [Omarchy marketplace](https://plugins.omarchy.org/plugin.html?id=io.github.rystedtcreative.clickwheel)

The bar shows the current track inside a semi-transparent pill tinted from the album art (or a music note when idle). Click it to open ClickWheel: album art, track info, a scrubbable progress bar, and a tactile click wheel for playback, volume, players, and recently played tracks.

![ClickWheel on the Omarchy desktop](preview.png)

## Demo

| Opening & playback | Volume & menu navigation |
| --- | --- |
| ![ClickWheel opening and playback](assets/demo.gif) | ![ClickWheel volume control and menu navigation](assets/volume-and-menu.gif) |

Full-resolution recordings: [`assets/demo.mp4`](assets/demo.mp4) · [`assets/volume-and-menu.mp4`](assets/volume-and-menu.mp4) · [`assets/aurora.mp4`](assets/aurora.mp4)

### Aurora visualizer

![Aurora: northern lights in the album's colors, moving with the music below the progress bar](assets/aurora.gif)

### Close-up & bar readout

![ClickWheel close-up](assets/clickwheel-closeup.png)

![ClickWheel tinted bar pill](assets/bar-pill.png)

## Features

- **Click-wheel controls** — Center or bottom plays/pauses, left and right skip tracks, and `MENU` opens or steps back through the menu.
- **Rotary volume & menu navigation** — Drag in a circle on the wheel (or scroll over it) to adjust system volume in 5% steps on Now Playing, or to scroll through menus.
- **Dynamic album-art shell** — Samples the dominant vibrant hue from a local album cover to anodize the player shell and tint the bar pill. Falls back to your Omarchy theme when disabled or when no cover is available.
- **Remote artwork is off by default** — Covers served as `http` or `https` URLs are not requested until you turn on **Remote artwork** in Settings. When that setting is on, ClickWheel contacts the cover URL supplied by the media player, decodes a bounded local copy, and uses that copy for both the screen and Dynamic Color. The first time a player offers a remote cover, the screen explains that the setting is off.
- **Players & Recently Played** — Switch between active MPRIS players, browse your last 20 played tracks, seek back 15s / ahead 30s (or click/drag directly on the progress bar), and jump to Omarchy's audio output panel.
- **Draggable & persistent placement** — Drag ClickWheel by its status bar or metallic bezel to place it anywhere on the screen; it remembers its position per monitor.
- **Resizable** — Drag any corner to make ClickWheel smaller or larger, from 70% to 250% or as far as the screen allows. Text and the wheel are redrawn at each size, so they stay sharp. Double-click a corner to return to the standard size.
- **Always on Top mode** — Keep ClickWheel pinned above other windows until you dismiss it from the bar or with a keybinding.
- **Selectable retro & system fonts** — Defaults to bundled **Chicago LFL** (`ChicagoFLF`, public domain), with bundled **OpenMono Kinky** and **Omarchy System** (tracks your current Omarchy system font) available under **Settings → Font**, each previewed in its own typeface.
- **Visualizers** — Off by default. Under **Settings → Visualizer**, **Pulse** stands equalizer-style blocks on the progress bar, and **Aurora** hangs drifting northern lights below it in three colors from the album art (or from your theme when Dynamic Color is off or there is no cover). Both follow the overall loudness of your default audio output, so other sounds move them too, and they run only while music plays with Now Playing open.
- **Omarchy-native** — Follows `omarchy toggle animations`, supports both horizontal and vertical bars, and works with transparent bars.

## Install

```bash
omarchy plugin add https://github.com/rystedtcreative/omarchy-clickwheel.git --enable
```

You can also install it from the Omarchy menu under **Setup → Plugins → Add**.

> **Note:** Omarchy shell plugins run as unsandboxed QML inside `omarchy-shell`. Review the source before enabling.

### Bar placement

ClickWheel defaults to the `centerEnd` bar section. To place or move it manually:

```bash
omarchy bar put io.github.rystedtcreative.clickwheel --section centerEnd
```

### Optional keybinding

To toggle ClickWheel from anywhere, add a binding to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + CTRL + M", "ClickWheel", { panel = "io.github.rystedtcreative.clickwheel" })
```

Supported IPC actions: `open`, `close`, `show`, `hide`, `toggle`, `press <menu|play|prev|next|center>`, and `step <1|-1>`.

## Controls

### Bar widget

| Input | Action |
| --- | --- |
| Left-click | Open or close ClickWheel |
| Right-click | Play / pause |
| Middle-click | Next track |
| Scroll wheel | Previous / next track |

### ClickWheel popup

| Input | Action |
| --- | --- |
| Center button / bottom (`▶❙❙`) | Play / pause (or select item in a menu) |
| Left (`|◀◀`) / Right (`▶▶|`) | Previous / next track |
| Top (`MENU`) | Open menu, go back, or return to Now Playing |
| Circular drag / scroll on wheel | Adjust system volume (Now Playing) or scroll menu items |
| Click / drag progress bar | Seek within the current track (when supported by the player) |
| Drag status bar or outer bezel | Reposition ClickWheel on the current monitor |
| Drag a corner | Resize ClickWheel |
| Double-click a corner | Return to the standard size |

## Settings

Settings can be toggled directly inside ClickWheel under **MENU → Settings**, or configured in `~/.config/omarchy/shell.json`:

```json
{ "id": "io.github.rystedtcreative.clickwheel", "dynamicColor": true, "remoteArtwork": false, "alwaysOnTop": false, "font": "Chicago LFL", "visualizer": "None", "size": 100 }
```

| Key | Type | Default | Description |
| --- | --- | --- | --- |
| `dynamicColor` | boolean | `true` | Color the anodized shell and bar pill from the current album art |
| `remoteArtwork` | boolean | `false` | Fetch `http`/`https` album covers from the URL supplied by the media player |
| `alwaysOnTop` | boolean | `false` | Keep ClickWheel open until dismissed from the bar or keybinding |
| `font` | enum | `"Chicago LFL"` | Display typeface: `"Chicago LFL"` (bundled), `"OpenMono Kinky"`, or `"Omarchy System"` |
| `visualizer` | enum | `"None"` | Progress bar animation: `"None"`, `"Pulse"`, or `"Aurora"` |
| `size` | integer | `100` | Size in percent of the standard size, from `70` to `250`; shared by all monitors |

## Dependencies

- **Omarchy 4.5 / 4.6+** (`omarchy-shell` / Quickshell with MPRIS, PipeWire, and UPower services)
- **ImageMagick (`magick`)** — required to show album art. ClickWheel identifies JPEG, PNG, WebP, and GIF covers from the file header, then decodes only the first frame with that coder into a local PNG no larger than 512×512. Images wider or taller than 4096 pixels, files larger than 5 MB, and decode work that runs past 8 seconds are rejected. Without `magick`, the screen shows no cover and Dynamic Color falls back to the theme.
- **`curl`** *(optional)* — used only when **Remote artwork** is on, to download a cover of at most 5 MB from the player’s `http` or `https` URL.

State files are stored locally under `~/.local/state/omarchy/`, created with mode `0600` from the first write:
- `clickwheel-recent.json` — recently played tracks (up to 20 entries)
- `clickwheel-place.json` — saved per-monitor widget positions
- `clickwheel-notice.json` — whether the remote-artwork note has been dismissed

Decoded covers are cached under `~/.cache/omarchy/clickwheel/art/` with mode `0600`.

## Update & Remove

```bash
# Update to the latest version
omarchy plugin update io.github.rystedtcreative.clickwheel

# Disable and remove
omarchy plugin remove io.github.rystedtcreative.clickwheel
```

## Development & Validation

```bash
omarchy plugin validate .
node clickwheel.test.js
```

`clickwheel.test.js` covers the text helpers, cover colors, the visualizer’s motion, the cover decoder, and private state writes.

## License

[MIT](LICENSE)
