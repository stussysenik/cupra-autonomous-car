## Simulated sensor backends.
## Lets the studio run on a T480 with zero hardware — generates plausible
## LiDAR / CAN / GPS / IMU streams so the UI and pipeline are real from day one.
## Real backends (SocketCAN, Velodyne, etc.) slot in behind the same interface.

import std / [random, times, math]
import types, mathx

type
  SimLidar* = object
    rng: Rand
    range*: float32          ## meters
    pointsPerRing*: int
    rings*: int
    t*: float32

  SimCan* = object
    rng: Rand
    t*: float32
    baseSpeed*: float32

  SimGps* = object
    rng: Rand
    t*: float32
    baseLat*, baseLon*: float64

  SimImu* = object
    rng: Rand
    t*: float32

proc initSimLidar*(range = 50.0f, rings = 16, pts = 360): SimLidar =
  result.rng = initRand(0xC0FFEE)
  result.range = range
  result.rings = rings
  result.pointsPerRing = pts

proc tick*(s: var SimLidar, pc: var PointCloud, dt: float32) =
  ## Fan of rays — synthetic but correctly shaped for the viewport.
  s.t += dt
  pc.points.setLen(0)
  pc.intensities.setLen(0)
  for ring in 0 ..< s.rings:
    let y = (float32(ring) / float32(s.rings - 1)) * 2.0 - 1.0
    for i in 0 ..< s.pointsPerRing:
      let a = (float32(i) / float32(s.pointsPerRing)) * 2f * PI
      let r = s.range * (0.8f + 0.2f * s.rng.rand(1.0f))
      pc.points.add(vec3(cos(a) * r, y * 3.0f, sin(a) * r))
      pc.intensities.add 0.5f + 0.5f * s.rng.rand(1.0f)
  pc.stamp = Timestamp(getTime().toUnix * 1_000_000 + getTime().nanosecond div 1000)

proc initSimCan*(baseSpeed = 65.0f): SimCan =
  result.rng = initRand(0xBEEF)
  result.baseSpeed = baseSpeed

proc tick*(s: var SimCan, frame: var CanFrame, dt: float32) =
  s.t += dt
  frame.id = 0x1A0   ## wheel-speed group (VW common)
  frame.dlc = 8
  let spd = s.baseSpeed + 2.0f * sin(s.t) + s.rng.rand(1.0f)
  let raw = uint32(spd * 100.0f)   ## 0.01 km/h per bit
  frame.data[0] = byte(raw and 0xFF)
  frame.data[1] = byte((raw shr 8) and 0xFF)
  frame.data[2] = byte((raw shr 16) and 0xFF)
  frame.data[3] = byte((raw shr 24) and 0xFF)
  frame.stamp = Timestamp(getTime().toUnix * 1_000_000 + getTime().nanosecond div 1000)
  frame.bus = 0

proc initSimGps*(lat = 41.3874, lon = 2.1686): SimGps =  ## Barcelona — Cupra HQ
  result.rng = initRand(0xCAFE)
  result.baseLat = lat
  result.baseLon = lon

proc tick*(s: var SimGps, fix: var GpsFix, dt: float32) =
  s.t += dt
  fix.lat = s.baseLat + s.rng.rand(1e-4)
  fix.lon = s.baseLon + s.rng.rand(1e-4)
  fix.alt = 50.0 + s.rng.rand(2.0)
  fix.hdop = 0.8f
  fix.fixQuality = 1
  fix.stamp = Timestamp(getTime().toUnix * 1_000_000 + getTime().nanosecond div 1000)

proc initSimImu*(): SimImu =
  result.rng = initRand(0x1234)

proc tick*(s: var SimImu, imu: var ImuSample, dt: float32) =
  s.t += dt
  imu.accel = vec3(s.rng.rand(0.2f), 9.81f + s.rng.rand(0.1f), s.rng.rand(0.2f))
  imu.gyro = vec3(s.rng.rand(0.05f), s.rng.rand(0.05f), s.rng.rand(0.05f))
  imu.stamp = Timestamp(getTime().toUnix * 1_000_000 + getTime().nanosecond div 1000)
