## Driving-experience HUD prototype.
## Renders a gauge-style heads-up experience into the current ImGui window via
## its draw list: speedometer arc + needle, autonomy badge, a top-down corridor
## view of detected objects, route progress, and alert indicators.
##
## Pure drawing — no state mutation. Call `renderHud` once per frame after
## `igBegin`; it reads the world model + plan + hud state and paints at the
## cursor. Designed to run on a T480: all immediate-mode 2D, no textures.

import std / [math, strformat]
import nimgl / [imgui]
import ../studio/src/types
import ../core/ai_types

# ── palette (ABGR, ImGui's native ImU32 order) ───────────────────────────────

func abgr(r, g, b: uint8; a: uint8 = 255'u8): uint32 =
  (uint32(a) shl 24) or (uint32(b) shl 16) or (uint32(g) shl 8) or uint32(r)

const
  cBg*        = abgr(10, 10, 16)
  cDim*       = abgr(60, 60, 72)
  cAccent*    = abgr(0, 200, 255)      ## Cupra cyan
  cGood*      = abgr(50, 230, 120)     ## green
  cWarn*      = abgr(50, 180, 255)     ## amber
  cDanger*    = abgr(40, 70, 255)      ## red
  cText*      = abgr(230, 230, 240)
  cVehicle*   = abgr(80, 160, 255)
  cPedes*     = abgr(50, 200, 255)
  cCyclist*   = abgr(60, 230, 140)

# ── small drawing helpers ─────────────────────────────────────────────────────

func dl(): ptr ImDrawList = igGetWindowDrawList()

func text(pos: ImVec2; col: uint32; s: string) =
  dl().addText(pos, col, s.cstring)

func textCentered(center: ImVec2; halfW: float32; col: uint32; s: string) =
  ## crude center via fixed char width (monospace-ish, good enough for gauges)
  let cw = 7.0f
  let x = center.x - (s.len.float32 * cw * 0.5f)
  dl().addText(ImVec2(x: x, y: center.y), col, s.cstring)

func needle(cx, cy, radius, angle: float32; col: uint32; thick: float32; len = 0.82f) =
  ## angle in radians, 0 = up. Draws a needle from center outward.
  let x = cx + sin(angle) * radius * len
  let y = cy - cos(angle) * radius * len
  dl().addLine(ImVec2(x: cx, y: cy), ImVec2(x: x, y: y), col, thick)

# ── speedometer ───────────────────────────────────────────────────────────────

proc drawSpeedometer(cx, cy, radius: float32; speedKmh, maxKmh: float32; engaged: bool) =
  let d = dl()
  ## ring background
  d.addCircleFilled(ImVec2(x: cx, y: cy), radius, cDim, 48)
  d.addCircle(ImVec2(x: cx, y: cy), radius, cText, 48, 2.0f)
  ## active arc: -135deg (left) .. +135deg (right) maps 0..max
  let startA = 2.35619f   ## 135deg
  let endA   = 3.92699f   ## 225deg
  let frac   = clamp(speedKmh / maxKmh, 0, 1)
  let span   = (endA - startA) * frac
  d.pathClear()
  d.pathArcToFast(ImVec2(x: cx, y: cy), radius * 0.88f,
                  (int32(startA / 0.523f) + 12) mod 12,
                  (int32((startA + span) / 0.523f) + 12) mod 12)
  let col = if engaged: cAccent elif frac > 0.8f: cWarn else: cGood
  d.pathStroke(col, 0.ImDrawFlags, radius * 0.18f)
  ## needle
  let na = startA + span
  needle(cx, cy, radius * 0.9f, na - 2.35619f + 0.5f, cText, 3.0f)
  ## speed number
  textCentered(ImVec2(x: cx, y: cy + radius * 0.1f), radius, cText, &"{speedKmh:0.0f}")
  textCentered(ImVec2(x: cx, y: cy + radius * 0.45f), radius, cDim, "km/h")

# ── autonomy badge ────────────────────────────────────────────────────────────

proc drawAutonomyBadge(x, y: float32; engaged: bool; reason: string) =
  let d = dl()
  let w = 150.0f; let h = 44.0f
  let col = if engaged: cAccent else: cDim
  d.addRectFilled(ImVec2(x: x, y: y), ImVec2(x: x + w, y: y + h), col, 8.0f)
  if engaged:
    d.addRect(ImVec2(x: x, y: y), ImVec2(x: x + w, y: y + h), cText, 8.0f, 0.ImDrawFlags, 2.0f)
  let label = if engaged: "AUTONOMY" else: "MANUAL"
  let lc = if engaged: cBg else: cText
  textCentered(ImVec2(x: x + w * 0.5f, y: y + h * 0.3f), w, lc, label)
  textCentered(ImVec2(x: x + w * 0.5f, y: y + h * 0.75f), w, if engaged: cBg else: cDim,
               if engaged: "ENGAGED" else: "READY")

# ── corridor view (top-down) ──────────────────────────────────────────────────

proc drawCorridor(x, y, w, h: float32; world: WorldModel) =
  let d = dl()
  d.addRectFilled(ImVec2(x: x, y: y), ImVec2(x: x + w, y: y + h), cBg, 6.0f)
  d.addRect(ImVec2(x: x, y: y), ImVec2(x: x + w, y: y + h), cDim, 6.0f, 0.ImDrawFlags, 1.5f)
  ## ego car (center bottom)
  let egoX = x + w * 0.5f; let egoY = y + h * 0.92f
  d.addTriangleFilled(
    ImVec2(x: egoX, y: egoY - 10), ImVec2(x: egoX - 8, y: egoY + 8),
    ImVec2(x: egoX + 8, y: egoY + 8), cAccent)
  ## map objects: z(forward) -> up the screen, x(left) -> across. Scale to fit.
  let scaleX = w * 0.5f / 10.0f      ## +-10m across
  let scaleY = h * 0.9f / 40.0f      ## 0..40m ahead
  for o in world.objects:
    if o.position.z < 0 or o.position.z > 40: continue
    let ox = egoX + o.position.x * scaleX
    let oy = egoY - o.position.z * scaleY
    let col = case o.kind
      of okVehicle: cVehicle
      of okPedestrian: cPedes
      of okCyclist: cCyclist
      else: cDim
    let r = if o.kind == okPedestrian: 4.0f else: 7.0f
    d.addCircleFilled(ImVec2(x: ox, y: oy), r, col, 12)
  text(ImVec2(x: x + 6, y: y + 4), cDim, "corridor")

# ── route progress ────────────────────────────────────────────────────────────

proc drawRouteProgress(x, y, w: float32; plan: Plan) =
  let d = dl()
  let h = 16.0f
  let total = plan.route.waypoints.len
  let cur = min(plan.progress, total)
  d.addRectFilled(ImVec2(x: x, y: y), ImVec2(x: x + w, y: y + h), cDim, 4.0f)
  if total > 0:
    let fw = w * (cur.float32 / total.float32)
    d.addRectFilled(ImVec2(x: x, y: y), ImVec2(x: x + fw, y: y + h), cAccent, 4.0f)
  text(ImVec2(x: x, y: y + h + 3), cDim,
       &"route: {plan.route.name}  ({cur}/{total})")

# ── alerts ────────────────────────────────────────────────────────────────────

proc drawAlerts(x, y: float32; world: WorldModel) =
  var ay = y
  for o in world.objects:
    if o.position.z > 0 and o.position.z < 12 and abs(o.position.x) < 2.5:
      let (label, col) = case o.kind
        of okPedestrian: ("! PEDESTRIAN", cDanger)
        of okVehicle:    ("! VEHICLE AHEAD", cWarn)
        of okCyclist:    ("! CYCLIST", cWarn)
        else:            ("! OBSTACLE", cWarn)
      text(ImVec2(x: x, y: ay), col, label)
      ay += 16

# ── main entry ────────────────────────────────────────────────────────────────

proc renderHud*(x, y, w: float32; speedKmh: float32; engaged: bool;
               reason: string; world: WorldModel; plan: Plan) =
  ## Lay out the full HUD at (x,y) within a w-wide region. The window draw list
  ## works in screen space, so we translate the origin by the window's screen pos.
  var wpos: ImVec2
  igGetWindowPosNonUDT(wpos.addr)
  let ox = wpos.x + x; let oy = wpos.y + y
  let r = 62.0f
  drawSpeedometer(ox + r + 10, oy + r + 16, r, speedKmh, 130.0f, engaged)
  drawAutonomyBadge(ox + r * 2 + 24, oy + 16, engaged, reason)
  let corridorX = ox + r * 2 + 24
  drawCorridor(corridorX, oy + 66, 150, 150, world)
  drawRouteProgress(ox, oy + r * 2 + 30, w, plan)
  drawAlerts(ox, oy + r * 2 + 56, world)
