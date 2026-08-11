# CUPRA — Autonomous Car Software Studio

> Open-source autonomy studio. Lowest-footprint AI. Runs on a ThinkPad T480.
> Built for VW-group architectures (Cupra, Škoda, Porsche) and analog retrofits.

## The bet

The $10B autonomy companies are vertically integrated black boxes. We're building the
**open studio** — the UI/UX driving experience + sensor/CAN toolchain + pluggable
autonomy layer — that any engineer can run on a laptop and any garage can put in a car.

## v1: The Studio (Nim + IMGUI)

A real, runnable desktop app:

- **Sensor visualization** — LiDAR point clouds, camera, GPS/IMU, CAN/CAN-FD decode
- **VW-group CAN** — Cupra / Škoda / Porsche bus decoding & DBC support
- **Analog retrofit bring-up** — bring your own sensor, plug it in, see it live
- **Driving-experience HUD** — the UI/UX layer we own, prototype it here first
- **Plugin architecture** — every car architecture is a module
- **Low footprint** — targets a ThinkPad T480 (8GB RAM, dual-core, no GPU required)

## Stack

| Layer    | Choice                                            |
|----------|---------------------------------------------------|
| Core     | Nim (compiles to C, tiny binaries, fast compile)  |
| UI       | IMGUI via `niGui` / `cimgui`                      |
| Graphics | OpenGL 2.1 (broad compat) / WebGL fallback        |
| Bus      | CAN via SocketCAN / PCAN / virtual CAN for dev    |
| AI       | Pluggable — ONNX Runtime / custom, swappable      |

## Build

```bash
# requires Nim >= 2.0, nimble, a C compiler
nimble install
nimble run studio
```

## Project layout

```
studio/      The IMGUI desktop app (the product)
core/        Shared kernel: types, math, logging, plugin host
sensors/     Sensor backends: LiDAR, camera, GPS, IMU
can/         CAN/CAN-FD: SocketCAN, DBC decode, VW-group profiles
telemetry/   Recording, replay, time sync
ui/          Driving-experience HUD components
plugins/     Per-architecture modules (cupra, skoda, porsche, analog)
hardware/    Wiring guides, BOMs, retrofit docs
docs/        Engineering notes, architecture decisions
```

## Status

**v0.0.1** — scaffolding. Studio boots, shows a sensor dashboard, renders a live
point-cloud widget. Everything after this is real code.

---

*Engineering-led. UI/UX-owned. Open from day one.*
