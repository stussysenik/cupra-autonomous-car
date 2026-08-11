## Planning — turns a Route + WorldModel into drive intents.
## v0.0.2: pure-pursuit geometric controller toward the next waypoint, with a
## reactive brake if an object intrates the corridor ahead. Data-oriented:
## `decide` is a pure function of (world, plan); the studio applies the intent.

import std / [math, strformat]
import ../studio/src/types
import ai_types

type
  Intent* = object
    steerNorm*: float32   ## -1 (full left) .. +1 (full right)
    throttleNorm*: float32## 0..1
    brakeNorm*: float32   ## 0..1
    targetSpeedKmh*: float32
    reason*: string       ## human-readable, for the HUD / debug

const
  LookaheadMin*   = 3.0f
  LookaheadMax*   = 25.0f
  CorrHalfWidth*  = 2.0f   ## meters: object within this of centerline = hazard
  HazardDist*     = 15.0f  ## meters ahead: start braking
  ReachDist*      = 4.0f   ## meters: waypoint reached

func advance(plan: var Plan, egoPos: Vec3) =
  if plan.finished or plan.progress >= plan.route.waypoints.len: return
  let wp = plan.route.waypoints[plan.progress]
  let dx = wp.position.x - egoPos.x
  let dz = wp.position.z - egoPos.z
  if dx * dx + dz * dz <= ReachDist * ReachDist:
    inc plan.progress
    if plan.progress >= plan.route.waypoints.len:
      plan.finished = true

proc decide*(world: WorldModel, plan: var Plan, egoPos: Vec3): Intent =
  ## Pure-pursuit + corridor hazard check.
  advance(plan, egoPos)
  if plan.finished:
    return Intent(throttleNorm: 0, brakeNorm: 1, reason: "route complete")

  let wp = plan.route.waypoints[plan.progress]
  let dx = wp.position.x - egoPos.x
  let dz = wp.position.z - egoPos.z
  let dist = sqrt(dx * dx + dz * dz)

  ## steering: heading error → curvature (pure pursuit)
  let heading = arctan2(dx, dz)          ## 0 = straight ahead
  let lookahead = clamp(dist, LookaheadMin, LookaheadMax)
  let steer = clamp(2.0f * heading / lookahead, -1.0f, 1.0f)

  ## hazard: any object in the corridor within braking distance?
  var hazard = false
  for o in world.objects:
    if o.kind == okPedestrian or o.kind == okVehicle or o.kind == okCyclist:
      if o.position.z > 0 and o.position.z < HazardDist:
        if abs(o.position.x) < CorrHalfWidth:
          hazard = true
          break

  let target = if hazard: 0.0f else: wp.targetSpeedKmh
  result = Intent(
    steerNorm: steer,
    targetSpeedKmh: target,
    throttleNorm: if hazard: 0.0f else: clamp(target / 100.0f, 0.0f, 0.6f),
    brakeNorm: if hazard: 0.5f else: 0.0f,
    reason: if hazard: "braking: obstacle ahead"
            else: &"-> wp{plan.progress} @ {dist:0.1f}m"
  )
