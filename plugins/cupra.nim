## Cupra plugin — Tavascan / Born / Formentor MQB-EVO / MEB platforms.
## Registers the CAN profile and any Cupra-specific autonomy behaviors.

import std / tables
import ../studio/src/types
import ../can/vw_group
import ../plugins/plugin_host

proc cupraDecode*(frame: CanFrame): seq[(string, float32, string)] =
  let vw = decodeVw(frame)
  for s in vw.signals:
    result.add (s.name, s.value, s.unit)

proc cupraEncode*(signals: Table[string, float32]): CanFrame =
  ## Stub — Cupra-specific outbound frames (drive-by-wire commands) go here.
  result.id = 0x000
  result.dlc = 0

let cupraPlugin* = CanPlugin(
  plugin: Plugin(
    name: "cupra",
    kind: pkCanProfile,
    architectures: @["cupra"],
    version: "0.0.1"
  ),
  decode: cupraDecode,
  encode: cupraEncode
)
