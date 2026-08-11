## Applied-AI value types. Data-oriented: plain structs, no methods.
## The world model the perception pipeline produces and the planner consumes.

import ../studio/src/types

type
  ObjectKind* = enum
    okVehicle
    okPedestrian
    okCyclist
    okUnknown

  ## A detected object in ego-frame (meters). No orientation yet — v0.0.2 adds
  ## a fitted bounding box. Position is the cluster centroid.
  DetectedObject* = object
    kind*: ObjectKind
    position*: Vec3      ## ego-frame: x=left, y=up, z=forward
    velocity*: Vec3      ## m/s, estimated by the tracker (v0.0.2)
    confidence*: float32 ## 0..1
    points*: int         ## number of LiDAR points in the cluster
    id*: int             ## persistent track id (-1 = untracked)

  ## The full perceived world at one instant.
  WorldModel* = object
    objects*: seq[DetectedObject]
    stamp*: Timestamp
    egoSpeedKmh*: float32

  ## A route node — "everyday at this time do this route".
  Waypoint* = object
    position*: Vec3
    targetSpeedKmh*: float32

  Route* = object
    name*: string
    waypoints*: seq[Waypoint]

  Plan* = object
    route*: Route
    progress*: int       ## index of the next waypoint to reach
    finished*: bool
