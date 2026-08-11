# Cupra Autonomy Studio — project memory

## What this is
Open-source autonomy studio. Lowest-footprint AI + sensor/CAN/UI toolchain.
Runs on a ThinkPad T480 (8GB RAM, dual-core, no discrete GPU). Nim + IMGUI.

The $10B ambition is the outcome, not the v1. The v1 is the studio: a runnable
desktop app that visualizes sensors, decodes VW-group CAN, and prototypes the
driving-experience HUD. Everything else is what it becomes.

## Stack decisions (and why)
- **Nim** — compiles to C, tiny binaries (347KB release), fast compile, modern
  syntax, excellent C interop for CAN/LiDAR libs. Beats C++ dev loop, beats
  anything-GC for footprint.
- **nimgl** (not SDL2) — GLFW + OpenGL + bundled ImGui. No separate cimgui.so
  build... except it does need cimgui.so (see below). Switched from SDL2 because
  nimgl's GLFW path is cleaner and the ImGui impl ships with it.
- **nimgl's bundled ImGui** — older binding (no DockingEnable), proc names are
  `igGlfwInitForOpenGL` / `igOpenGL3NewFrame` / etc. (not `implXxx`). Enum values
  are unprefixed (`FirstUseEver`, not `ImGuiCond_FirstUseEver`).
- **cimgui.so** — must be compiled from nimgl's bundled cimgui sources
  (`~/.nimble/pkgs2/nimgl-*/nimgl/private/cimgui/`) and placed next to the binary.
  `scripts/build.sh` does this automatically.
- **No GLU** — `gluPerspective` not in nimgl. Implemented `perspective()` manually
  in `studio/src/mathx.nim`. Keeps the dep surface to core GL only.

## Architecture
- **Data-oriented.** Plain structs in `studio/src/types.nim`. No methods, no hidden
  state. UI = f(state): every frame rebuilds the IMGUI tree from immutable-ish state.
- **Plugin architecture.** Every car architecture is a Nim module under `plugins/`
  exporting a `Plugin` / `CanPlugin`. `plugins/plugin_host.nim` is the registry.
- **Sim-first, hardware-real.** Sensors are simulated (`sensors_sim.nim`) so the
  studio runs with zero hardware. Real backends (SocketCAN, Velodyte, OXTS) slot
  in behind the same interface.
- **VW-group CAN.** `can/vw_group.nim` decodes common MQB/MEB frame IDs for
  Cupra / Škoda / Porsche. DBC-driven decode comes in v0.1.

## Import path convention
- Modules inside `studio/src/` import each other by bare name: `import types`.
- Modules outside (`plugins/`, `can/`) use relative imports:
  `import ../studio/src/types`, `import ../plugins/plugin_host`.

## Build
```
scripts/build.sh dev       # fast debug build -> studio/bin/studio
scripts/build.sh release  # optimized     -> studio/bin/studio_release (347KB)
```
Requires: Nim >= 2.0, nimgl, nimgui, a C++ compiler (for cimgui.so), GLFW dev libs.

## Safety boundary
**The studio is a development tool, never a safety-critical controller.** Any
drive-by-wire outbound path is a separate, air-gated crate. No steer-by-wire
over IMGUI. Ever.

## Vehicle target order
v0.1 Cupra + Škoda (MEB/MQB) → v0.2 Porsche (PPE) + analog retrofit → v0.3 drive-by-wire.

## Status (v0.0.1)
Scaffolding complete. All 8 modules typecheck clean. Binary compiles (894KB dev /
347KB release) and runs the main loop. Next: wire the GL viewport into the
LiDAR child window, add SocketCAN backend, add the DBC editor.
