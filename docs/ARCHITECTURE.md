# Architecture

## The thesis

Autonomy is a **tooling problem** before it's an AI problem. The $10B companies
(Waymo, Cruise, Tesla) own the full stack and publish nothing. We own the
**studio** — the open layer where engineers *develop, visualize, and own the
driving experience* — and we run it on commodity hardware.

## v0.0.1 — the studio boots

```
┌──────────────────────────────────────────────────────────┐
│                    Studio (Nim + IMGUI)                  │
│  ┌─────────┐ ┌──────────┐ ┌──────┐ ┌─────┐ ┌────────┐  │
│  │ LiDAR   │ │ CAN/FD   │ │ GPS  │ │ IMU │ │ HUD    │  │
│  │ viewport│ │ decode   │ │ view │ │ view│ │ proto  │  │
│  └────┬────┘ └────┬─────┘ └──┬───┘ └──┬──┘ └───┬────┘  │
│       └───────────┴──────────┴────────┴─────────┘       │
│                          │                               │
│                   ┌──────▼──────┐                        │
│                   │  Sensor Bus │  (timestamped, replay) │
│                   └──────┬──────┘                        │
│               ┌──────────┼──────────┐                    │
│          ┌────▼───┐ ┌────▼───┐ ┌───▼────┐               │
│          │ Cupra  │ │ Škoda  │ │Porsche │  ...plugins   │
│          │ plugin │ │ plugin │ │ plugin │               │
│          └────────┘ └────────┘ └────────┘               │
└──────────────────────────────────────────────────────────┘
```

## Principles

1. **Data-oriented.** Plain structs (`types.nim`). No methods, no hidden state.
2. **UI = f(state).** Every frame rebuilds the IMGUI tree from immutable-ish state.
3. **Plugin architecture.** Every car architecture is a module. Add Porsche by
   dropping a `plugins/porsche.nim` that exports a `Plugin`.
4. **Sim-first, hardware-real.** Sensors are simulated so the studio runs on a
   T480 with zero hardware. Real backends (SocketCAN, Velodyne, OXTS) slot in
   behind the same interface.
5. **Lowest footprint.** Nim compiles to C. No runtime. No GC pressure in the
   hot path. Target: runs smooth on 8GB RAM, dual-core, no discrete GPU.

## Vehicle targets (phase order)

| Phase | Target              | Bus        | Notes                              |
|-------|---------------------|------------|------------------------------------|
| v0.1  | Cupra (Born/Tavascan)| CAN-FD/MEB | first-party, you want to own this  |
| v0.1  | Škoda (Enyaq)       | CAN-FD/MEB | shared VW-group bus, easy second   |
| v0.2  | Porsche (Taycan)    | CAN-FD/PPE | premium, PPE bus differs slightly  |
| v0.2  | Analog retrofit     | serial/DIY | old manual cars, bring-your-own    |
| v0.3  | drive-by-wire       | outbound   | **safety-critical, separate track**|

## The "software factory" layer (v1+)

- **Replay engine** — record real drives, replay deterministically.
- **CI for autonomy** — regression-test perception/planning against recorded logs.
- **DBC editor** — edit CAN databases in-studio.
- **ML pipeline** — ONNX Runtime integration, train in Python, infer in Nim.
- **OTA-style deploy** — push a plugin to a car the same way you'd `nimble install`.

## Safety boundary

**The studio is a development tool, never a safety-critical controller.** Any
drive-by-wire outbound path is a separate, air-gated crate with its own review
process. We do not ship `steer-by-wire` over IMGUI in v0.0.x. Ever.

## v0.0.2 — the studio perceives and plans

New modules:

| Module            | Responsibility                                            |
|-------------------|-----------------------------------------------------------|
| `core/perception` | Euclidean clustering → object classification (real-time)  |
| `core/planning`   | Pure-pursuit controller + corridor hazard brake           |
| `core/ai_types`   | World model + detected-object value types                 |
| `ui/hud`          | Gauge-style driving-experience HUD (speedo, corridor, AI) |
| `gen/*`           | LaTeX + Manim doc-generation factory                      |

The LiDAR point cloud now renders **inside** its window (GL scissor/viewport
clipping), not behind the UI. The AI cockpit runs perception + planning live
and renders detected objects into the HUD corridor view. The doc factory emits
compileable `.tex` and valid Manim scenes from the module graph in one command.
