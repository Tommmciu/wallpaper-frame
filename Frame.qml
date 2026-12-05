import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Ui

Item {
  id: root

  // Rounding and outer gap now come from the shell's central Style singleton
  // (which polls hyprctl ONCE, shared across the whole shell) instead of a
  // second, private hyprctl poll running inside this plugin. Killing that
  // duplicate keeps one source of truth for Hyprland values.
  readonly property int rounding: Style.cornerRadius
  // Style.gapsOut is HALF of Hyprland's general:gaps_out (the shell halves it
  // for panels/notifications). The frame's corner must span the FULL gap plus
  // the rounding radius to mask the wallpaper between the rounded window
  // corner and the screen edge, so we double it back.
  readonly property int gap: Style.gapsOut * 2

  // Theme-driven configuration (from shell.toml [wallpaper-frame] section)
  // with fallbacks: theme → shell.json plugin config → hardcoded defaults
  function themeValue(key, fallback) {
    var v = Commons.Color.shellValues["wallpaper-frame." + key]
    return (typeof v === "string" && v.length > 0) ? v : fallback
  }
  function themeBool(key, fallback) {
    var v = themeValue(key, "")
    if (v === "") return fallback
    return v === "true" || v === "1" || v === "yes"
  }
  function themeNumber(key, fallback) {
    var v = themeValue(key, "")
    if (v === "") return fallback
    var n = Number(v)
    return isFinite(n) ? n : fallback
  }
  function themeColor(key, fallback) {
    var v = themeValue(key, "")
    if (v === "") return fallback
    // Support hex, named colors, or shell.toml role references
    var c = Geometry.canonicalColor(v, 1)
    return (typeof c === "string" && c !== v && v.charAt(0) !== "#") ? fallback : c
  }

  // Include gaps in radius calculation: theme → plugin config → true
  readonly property bool includeGapsEffective: themeBool("include-gaps", settings.includeGaps !== false)

  // Radius: theme → plugin config ("auto" = Hyprland rounding + gaps) → auto
  readonly property int radius: (function() {
    var r = themeValue("radius", settings.radius)
    if (r === undefined || r === "auto") return rounding + (includeGapsEffective ? gap : 0)
    var n = Number(r)
    return isFinite(n) ? Math.max(0, Math.round(n)) : rounding + (includeGapsEffective ? gap : 0)
  })()

  // Corner color: theme → plugin config ("bar" = Commons.Color.bar.background) → bar background
  readonly property color frameColor: (function() {
    var c = themeValue("color", settings.color)
    if (c === undefined || c === "bar") return Commons.Color.bar.background
    var parsed = Geometry.canonicalColor(c, 1)
    return (typeof parsed === "string" && parsed !== c && c.charAt(0) !== "#") ? Commons.Color.bar.background : parsed
  })()

  // Glassy alpha: theme → 0.35 (matches bar's glassBackground)
  readonly property real glassyAlpha: themeNumber("glassy-alpha", 0.35)

  // Glassy bar uses semi-transparent background. Match that for corners.
  readonly property color glassFrameColor: Qt.rgba(frameColor.r, frameColor.g, frameColor.b, Math.min(frameColor.a, glassyAlpha))

  // Use solid color for opaque, semi-transparent for glassy
  readonly property color effectiveFrameColor: barLook === "glassy" ? glassFrameColor : frameColor

  // Third-party shell.bar exposes position/size/visibility, but not live
  // transparency. shell.barConfig is a snapshot, so watch the source file
  // directly for reliable updates after bar gestures and CLI changes.
  property var shell: null
  property var settings: ({})
  property var configuredBar: ({})
  // The bar's background look: opaque (solid), glassy (see-through, blurred
  // behind), or none (fully invisible). The live bar exposes transparent +
  // glassy bools; the config snapshot stores background as a string. This is a
  // three-way distinction because glassy is a real third state that reads as
  // transparent === false — the old boolean could not tell opaque from glassy.
  readonly property string barLook: shell && shell.bar && ("transparent" in shell.bar)
    ? (shell.bar.transparent === true ? "none"
       : shell.bar.glassy === true ? "glassy"
       : "opaque")
    : (configuredBar.background === "none" ? "none"
       : configuredBar.background === "glassy" ? "glassy"
       : "opaque")
  readonly property bool barHidden: !!(shell && shell.bar && shell.bar.barHidden)
  readonly property string barPosition: shell && shell.bar ? shell.bar.position : (configuredBar.position || "top")
  // Follow bar position: theme → plugin config → true
  readonly property bool followBarEffective: themeBool("follow-bar", settings.followBar !== false)

  // Hide when bar hidden: theme → plugin config → false
  readonly property bool hideWhenBarHiddenEffective: themeBool("hide-when-bar-hidden", settings.hideWhenBarHidden === true)

  // Show rounded corners for opaque and glassy bars (solid or frosted).
  // Hide only when bar is fully transparent (none) or explicitly disabled.
  // When followBar is enabled, only show corners on the bar's edge.
  readonly property bool frameHidden: settings.enabled === false
    || barLook === "none"
    || (hideWhenBarHiddenEffective && barHidden)

  // Determine which corners to show based on bar position when following bar.
  // If followBar is disabled or corners explicitly configured, use settings.
  // Corners from theme (comma-separated, or "auto") → plugin config → auto by bar position
  readonly property var effectiveCorners: (function() {
    var themeCorners = themeValue("corners", "")
    if (themeCorners && themeCorners !== "auto") {
      return themeCorners.split(",").map(function(c) { return c.trim() })
    }
    if (followBarEffective && !Array.isArray(settings.corners)) {
      return (root.barPosition === "top" ? ["top-left", "top-right"]
          : root.barPosition === "bottom" ? ["bottom-left", "bottom-right"]
          : root.barPosition === "left" ? ["top-left", "bottom-left"]
          : root.barPosition === "right" ? ["top-right", "bottom-right"]
          : ["top-left", "top-right", "bottom-left", "bottom-right"])
    }
    return Array.isArray(settings.corners) ? settings.corners : ["top-left", "top-right", "bottom-left", "bottom-right"]
  })()

  function loadConfig(raw) {
    try {
      var config = JSON.parse(raw)
      var entries = Array.isArray(config.plugins) ? config.plugins : []
      var next = {}
      for (var i = 0; i < entries.length; ++i) {
        if (entries[i].id === "io.github.tommmciu.wallpaper-frame") {
          next = entries[i]
          break
        }
      }
      configuredBar = config.bar || {}
      settings = next
    } catch (error) {
      console.warn("wallpaper-frame: keeping previous settings; invalid shell.json: " + error)
    }
  }

  FileView {
    id: configFile
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    onLoaded: root.loadConfig(text())
    onFileChanged: configReload.restart()
  }
  Timer {
    id: configReload
    interval: 40
    onTriggered: configFile.reload()
  }

  // Live Hyprland edits to rounding/gaps are picked up by nudging the central
  // Style singleton: the shell only re-polls Style on theme apply, so a plain
  // `configreloaded` would otherwise leave these values stale until the next
  // theme switch or shell restart. Style re-runs hyprctl and its cornerRadius /
  // gapsOut property changes propagate into the bindings above automatically.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "configreloaded") Style.scheduleRefresh()
    }
  }

  IpcHandler {
    target: "wallpaper-frame"
    function refresh(): void {
      Style.scheduleRefresh()
      configFile.reload()
    }
    function status(): string {
      return JSON.stringify({
        barLook: root.barLook,
        transparent: root.barLook === "none",
        glassy: root.barLook === "glassy",
        configuredTransparent: root.configuredBar.transparent === true,
        configuredBackground: root.configuredBar.background || "opaque",
        hasLiveTransparency: !!(root.shell && root.shell.bar && ("transparent" in root.shell.bar)),
        hidden: root.frameHidden,
        barPosition: root.barPosition,
        barHidden: root.barHidden,
        followBar: root.followBarEffective,
        hideWhenBarHidden: root.hideWhenBarHiddenEffective,
        includeGaps: root.includeGapsEffective,
        corners: root.effectiveCorners,
        color: String(root.frameColor),
        effectiveColor: String(root.effectiveFrameColor),
        glassyAlpha: root.glassyAlpha,
        radius: root.radius
      })
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      property int cornerRadius: root.radius
      property color cornerColor: root.effectiveFrameColor

      screen: modelData
      visible: !root.frameHidden && root.radius > 0 && !remapping
      color: "transparent"
      anchors { top: true; bottom: true; left: true; right: true }
      // Normal respects the bar's reserved edge without reserving space itself.
      // Ignore instead places the masks at the physical display corners.
      exclusionMode: root.settings.followBar !== false ? ExclusionMode.Normal : ExclusionMode.Ignore
      exclusiveZone: 0
      WlrLayershell.namespace: "omarchy-wallpaper-frame"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region {}

      readonly property bool remapping: false

      Repeater {
        model: 4
        Shape {
          id: cornerShape
          required property int index
          readonly property bool isRight: index % 2 === 1
          readonly property bool isBottom: index >= 2
          readonly property string cornerName: (isBottom ? "bottom-" : "top-") + (isRight ? "right" : "left")
          visible: root.effectiveCorners.indexOf(cornerName) !== -1
          width: panel.cornerRadius
          height: panel.cornerRadius
          x: isRight ? panel.width - panel.cornerRadius : 0
          y: isBottom ? panel.height - panel.cornerRadius : 0
          rotation: isBottom ? (isRight ? 180 : 270) : (isRight ? 90 : 0)
          preferredRendererType: Shape.CurveRenderer
          layer.enabled: true
          layer.smooth: true
          ShapePath {
            strokeColor: "transparent"
            strokeWidth: 0
            fillColor: panel.cornerColor
            startX: 0
            startY: 0
            PathAngleArc {
              moveToStart: false
              centerX: panel.cornerRadius
              centerY: panel.cornerRadius
              radiusX: panel.cornerRadius
              radiusY: panel.cornerRadius
              startAngle: 180
              sweepAngle: 90
            }
            PathLine { x: 0; y: 0 }
          }
        }
      }
    }
  }
}
