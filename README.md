# Wallpaper Frame

Rounds all four desktop corners on every monitor. Configure via `~/.config/omarchy/shell.json` or theme `shell.toml`; changes apply live without a shell restart.

## Install

```bash
omarchy plugin install io.github.tommmciu.wallpaper-frame
```

Or manually:

```bash
git clone https://github.com/Tommmciu/tomash.wallpaper-frame.git ~/.config/omarchy/plugins/io.github.tommmciu.wallpaper-frame
omarchy-shell shell reloadPlugins
```

## Configuration

### Via `shell.json` (machine-specific)

```json
{
  "id": "io.github.tomash.wallpaper-frame",
  "radius": "auto",
  "includeGaps": true,
  "color": "bar",
  "corners": ["top-left", "top-right", "bottom-left", "bottom-right"],
  "followBar": true,
  "hideWhenBarHidden": false
}
```

### Via `~/.config/omarchy/shell.toml` (theme-driven, live reload, survives theme switches)

```toml
[wallpaper-frame]
glassy-alpha = 0.35   # Alpha for glassy corners (matches bar)
color = "bar"         # "bar" or hex color
radius = "auto"       # "auto" or pixel number
include-gaps = true
corners = "auto"      # comma-separated or "auto" for bar edge
follow-bar = true
hide-when-bar-hidden = false
```

### Settings

| Setting | Values / Effect |
|---------|-----------------|
| `radius` / `radius` | `"auto"` follows Hyprland rounding; a number sets final radius in px. `0` hides frame. |
| `includeGaps` / `include-gaps` | With auto radius, add outer window gap. Default `true`. |
| `color` / `color` | `"bar"` follows theme bar background; hex color overrides. |
| `corners` / `corners` | Keep corner names; `[]` hides all. `"auto"` follows bar position. |
| `followBar` / `follow-bar` | `true` rounds desktop inside bar's reserved edge. `false` = physical screen edges. |
| `hideWhenBarHidden` / `hide-when-bar-hidden` | `true` hides frame with bar; `false` keeps desktop frame. |
| `glassy-alpha` | Alpha for glassy corners (default `0.35`, matches bar's `glassBackground`). |

### Bar States & Frame Behavior

| Bar state | Frame behavior |
|-----------|----------------|
| `opaque` | Solid corners shown |
| `glassy` | Semi-transparent corners **with matching Hyprland blur** |
| `none` | Hidden (no bar to frame) |

## Diagnostics

```sh
omarchy-shell wallpaper-frame status
omarchy-shell wallpaper-frame refresh
```

`status` reports `barLook` (`opaque`, `glassy`, `none`), `effectiveColor`, `glassyAlpha`, `radius`, and `effectiveCorners`.

## Theme Integration

All visual tokens read from `Color.shellValues["wallpaper-frame.*"]` with fallback chain:

```
Theme shell.toml → ~/.config/omarchy/shell.toml → shell.json plugin config → hardcoded defaults
```

Changes to `~/.config/omarchy/shell.toml` apply **live** (watched). Theme switches preserve your overrides.

## Hyprland Blur (for glassy)

Add to `~/.config/hypr/looknfeel.lua`:

```lua
hl.layer_rule({
  match = { namespace = "^omarchy-wallpaper-frame$" },
  blur = true,
  ignore_alpha = 0.3,
})
```

Then `hyprctl reload`.

## Removal

```bash
omarchy plugin remove io.github.tommmciu.wallpaper-frame
```

Or manually:

```bash
rm -rf ~/.config/omarchy/plugins/io.github.tommmciu.wallpaper-frame
omarchy-shell shell reloadPlugins
```

Remove the Hyprland layer rule if added.

## License

MIT