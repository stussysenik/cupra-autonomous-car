## VW-group CAN profile — Cupra / Škoda / Porsche shared MQB/MEB bus.
## Decodes the common frame IDs. This is the "each car architecture is a module"
## entry point: real DBC-driven decode comes in v0.1, this is the hand-rolled
## foundation so the studio shows real signal names from day one.

import std / strformat
import ../studio/src/types

type
  VwSignal* = object
    name*: string
    value*: float32
    unit*: string

  VwFrame* = object
    id*: uint32
    name*: string
    signals*: seq[VwSignal]

const
  ## Common VW-group MQB frame IDs (publicly documented, OBD/CAN-tapped)
  kWheelSpeed*   = 0x1A0
  kEngineSpeed*  = 0x280
  kSteerAngle*   = 0x300
  kGear*         = 0x3C0
  kVehicleSpeed* = 0x5F0
  kAutonomy*     = 0x600   ## driver-assist status (where equipped)

proc decodeVw*(f: CanFrame): VwFrame =
  result.id = f.id
  case f.id
  of kWheelSpeed:
    result.name = "WHEEL_SPEED"
    let raw = f.data[0].uint32 or (f.data[1].uint32 shl 8)
    result.signals.add VwSignal(name: "rear_left_kmh",  value: raw.float32 * 0.01f, unit: "km/h")
  of kEngineSpeed:
    result.name = "ENGINE_SPEED"
    let raw = f.data[0].uint16 or (f.data[1].uint16 shl 8)
    result.signals.add VwSignal(name: "rpm", value: raw.float32 * 0.25f, unit: "rpm")
  of kSteerAngle:
    result.name = "STEER_ANGLE"
    let raw = cast[int16](f.data[0].uint16 or (f.data[1].uint16 shl 8))
    result.signals.add VwSignal(name: "angle_deg", value: raw.float32 * 0.1f, unit: "deg")
  of kGear:
    result.name = "GEAR"
    result.signals.add VwSignal(name: "gear_raw", value: f.data[0].float32, unit: "")
  of kVehicleSpeed:
    result.name = "VEHICLE_SPEED"
    let raw = f.data[0].uint16 or (f.data[1].uint16 shl 8)
    result.signals.add VwSignal(name: "speed_kmh", value: raw.float32 * 0.01f, unit: "km/h")
  of kAutonomy:
    result.name = "AUTONOMY_STATUS"
    result.signals.add VwSignal(name: "engaged", value: (f.data[0] and 0x01).float32, unit: "")
    result.signals.add VwSignal(name: "level",    value: ((f.data[0] shr 1) and 0x07).float32, unit: "")
  else:
    result.name = &"UNKNOWN_0x{f.id:X}"

proc `$`*(f: VwFrame): string =
  result = &"[{f.name} @ 0x{f.id:X}] "
  for s in f.signals:
    result.add &"{s.name}={s.value:.2f}{s.unit} "
