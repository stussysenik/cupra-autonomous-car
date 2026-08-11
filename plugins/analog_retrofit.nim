## Analog retrofit plugin — old manual cars with no CAN bus.
## You bring your own sensors (Arduino/CAN-shield + aftermarket LiDAR/GPS),
## this plugin is the bring-up layer: raw serial → timestamped samples.
## This is what makes a 1970s Porsche 911 or a manual Miata a valid target.

import std / tables
import ../studio/src/types
import ../plugins/plugin_host

type
  RetrofitBus* = object
    ## A generic serial/UDP bus for aftermarket sensor rigs.
    port*: string          ## e.g. "/dev/ttyUSB0" or "udp://0.0.0.0:9000"
    baud*: int
    open*: bool

  RetrofitSample* = object
    kind*: SensorKind
    value*: float32         ## decoded scalar
    stamp*: Timestamp

proc analogDecode*(frame: CanFrame): seq[(string, float32, string)] =
  ## Analog rigs often tunnel sensor data over a single CAN ID from an
  ## Arduino bridge. Decode the multiplexed payload here.
  let mux = frame.data[0]
  case mux
  of 0x01:   ## steering encoder
    let raw = cast[int16](frame.data[1].uint16 or (frame.data[2].uint16 shl 8))
    result.add ("steer_angle_deg", raw.float32 * 0.1f, "deg")
  of 0x02:   ## wheel encoder speed
    let raw = frame.data[1].uint16 or (frame.data[2].uint16 shl 8)
    result.add ("speed_kmh", raw.float32 * 0.01f, "km/h")
  else:
    let name = "analog_mux_" & $mux
    result.add (name, frame.data[1].float32, "raw")

## analog rigs often can't transmit; read-only bring-up first, so encode is nil
let analogPlugin* = CanPlugin(
  plugin: Plugin(
    name: "analog_retrofit",
    kind: pkCanProfile,
    architectures: @["analog", "skoda", "cupra", "porsche"],
    version: "0.0.1"
  ),
  decode: analogDecode,
  encode: nil
)
