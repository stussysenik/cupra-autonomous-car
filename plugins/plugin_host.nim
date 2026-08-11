## Plugin host — every car architecture is a module.
## A plugin is a Nim module that exports a `Plugin` object conforming to the
## interface below. The studio discovers and loads them at boot.
##
## v0.0.1: static linking (compile plugins in). v0.1: dynamic via `nimscripter`
## or dlopen of compiled-to-C shared objects.

import std / [tables, strformat]
import ../studio/src/types

type
  PluginKind* = enum
    pkCanProfile
    pkSensor
    pkAutonomy
    pkUi

  Plugin* = object
    name*: string
    kind*: PluginKind
    architectures*: seq[string]   ## "cupra", "skoda", "porsche", "analog"
    version*: string

  ## The interface a CAN-profile plugin implements.
  CanPlugin* = object
    plugin*: Plugin
    decode*: proc(frame: CanFrame): seq[(string, float32, string)]   ## name, value, unit
    encode*: proc(signals: Table[string, float32]): CanFrame

  ## The interface a sensor plugin implements.
  SensorPlugin* = object
    plugin*: Plugin
    init*: proc()
    shutdown*: proc()
    tick*: proc(stamp: Timestamp)   ## publish into the global bus

  PluginRegistry* = object
    plugins*: seq[Plugin]
    canPlugins*: Table[string, CanPlugin]    ## keyed by architecture

proc register*(reg: var PluginRegistry, p: Plugin) =
  reg.plugins.add p
  case p.kind
  of pkCanProfile: discard   ## CanPlugin registered separately
  else: discard

proc registerCan*(reg: var PluginRegistry, arch: string, cp: CanPlugin) =
  reg.canPlugins[arch] = cp

proc findCan*(reg: PluginRegistry, arch: string): CanPlugin =
  if arch in reg.canPlugins:
    return reg.canPlugins[arch]

proc listByArch*(reg: PluginRegistry, arch: string): seq[Plugin] =
  for p in reg.plugins:
    if arch in p.architectures:
      result.add p
