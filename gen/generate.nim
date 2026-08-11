## Doc generator CLI — emits LaTeX + Manim from the studio's data.
## Run:  nim c -r gen/generate.nim [--out:path]
##
## Produces under --out (default docs/out/):
##   architecture.tex   — compileable architecture doc (pdflatex)
##   corridor.py         — Manim scene: driving corridor
##   perception.py       — Manim scene: perception pipeline
##   planning.py         — Manim scene: route planning
##
## This is the "full latex and manim useful generations" factory: one command
## regenerates all comms artifacts from the current module graph.

import std / [os, strformat, times, parseopt]
import latex_gen, manim_gen

proc writeArtifact(dir, name, content: string) =
  let path = dir / name
  writeFile(path, content)
  echo &"  -> {path} ({content.len} bytes)"

proc ensureDir(p: string) =
  if not dirExists(p): createDir(p)

proc main() =
  var outDir = "docs/out"
  var p = initOptParser()
  case p.kind
  of cmdEnd: discard
  of cmdArgument, cmdLongOption, cmdShortOption:
    if p.key == "out": outDir = p.val

  echo &"==> Cupra Autonomy Studio — doc generation"
  ensureDir(outDir)

  echo "[1/4] architecture.tex"
  let modules: seq[tuple[name, kind, desc: string]] = @[
    ("studio",      "app",  "IMGUI desktop app: sensor dashboard, viewport, HUD"),
    ("core/ai",     "lib",  "World model + detected-object value types"),
    ("core/perception", "lib", "Euclidean clustering → object classification"),
    ("core/planning",   "lib", "Pure-pursuit controller + corridor hazard brake"),
    ("can/vw_group",    "lib", "VW-group MQB/MEB CAN signal decode"),
    ("plugins/*",        "lib", "Per-architecture CAN/sensor plugins"),
    ("ui/hud",           "lib", "Driving-experience HUD (gauge-style)"),
    ("gen/*",            "tool", "LaTeX + Manim doc generators"),
  ]
  let overview = """
Cupra Autonomy Studio is an open-source autonomy development environment:
sensor visualization, VW-group CAN decode, a pluggable autonomy layer, and a
prototype driving-experience HUD — runnable on commodity hardware (ThinkPad T480).
This document describes the v0.0.2 architecture: a data-oriented, sim-first,
plugin-based studio where every car architecture is a module.
"""
  let doc = architectureDoc(
    title = "Cupra Autonomy Studio",
    author = "Cupra Autonomy",
    modules = modules,
    overview = overview,
  )
  writeArtifact(outDir, "architecture.tex", doc.emit)

  echo "[2/4] corridor.py"
  writeArtifact(outDir, "corridor.py", corridorScene().emit)

  echo "[3/4] perception.py"
  writeArtifact(outDir, "perception.py", perceptionScene().emit)

  echo "[4/4] planning.py"
  writeArtifact(outDir, "planning.py", planningScene().emit)

  echo "==> done. compile:  pdflatex {outDir}/architecture.tex"
  echo "==> render:    manim -pqh {outDir}/corridor.py DrivingCorridor"

when isMainModule:
  main()
