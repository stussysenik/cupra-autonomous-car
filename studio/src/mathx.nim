## Minimal math helpers. No external math lib — keep the footprint tiny.

import math, types, nimgl/opengl

func vec3*(x, y, z: float32): Vec3 = Vec3(x: x, y: y, z: z)

func clamp*(v, lo, hi: float32): float32 =
  if v < lo: lo elif v > hi: hi else: v

func lerp*(a, b, t: float32): float32 =
  a + (b - a) * t

func deg2rad*(d: float32): float32 =
  d * PI / 180.0

func rad2deg*(r: float32): float32 =
  r * 180.0 / PI

## Manual GLU-style perspective matrix (no GLU dependency — lean footprint).
proc perspective*(fovy, aspect, zNear, zFar: float32) =
  let f = 1.0f / tan(fovy * 0.5f)
  let nf = 1.0f / (zNear - zFar)
  var m: array[16, float32]
  m[0] = f / aspect; m[5] = f
  m[10] = (zFar + zNear) * nf
  m[11] = -1.0f
  m[14] = (2.0f * zFar * zNear) * nf
  glLoadMatrixf(m[0].addr)

## Running mean — O(1), no buffer. Sensor smoothing on a T480.
type
  RunningMean* = object
    n*: int
    mean*: float32

proc push*(rm: var RunningMean, x: float32) =
  inc rm.n
  rm.mean += (x - rm.mean) / float32(rm.n)

proc value*(rm: RunningMean): float32 = rm.mean

## Simple point-cloud bounds — used by the viewport to frame the scene.
func cloudBounds*(pc: PointCloud): tuple[min, max: Vec3] =
  var lo, hi: Vec3
  if pc.points.len == 0:
    lo = vec3(-1, -1, -1)
    hi = vec3(1, 1, 1)
    return (lo, hi)
  lo = pc.points[0]
  hi = pc.points[0]
  for p in pc.points:
    lo.x = min(lo.x, p.x); lo.y = min(lo.y, p.y); lo.z = min(lo.z, p.z)
    hi.x = max(hi.x, p.x); hi.y = max(hi.y, p.y); hi.z = max(hi.z, p.z)
  (lo, hi)
