## Perception pipeline — point-cloud segmentation → object detection.
## Real (if lean) Euclidean clustering: ground removal, then a grid-accelerated
## connected-component clusterer. Classifies each cluster by its spatial extent.
## Data-oriented: pure functions over WorldModel, no hidden state.

import std / [math, tables]
import ../studio/src/types, ../studio/src/mathx
import ai_types

const
  ## Clustering params (tuned for the sim's 50m range — calibrate on real data).
  ClusterRadius*   = 0.60f   ## meters: neighbourhood search radius
  ClusterMinPts*   = 4       ## minimum points to form a cluster
  GroundY*         = -1.5f   ## below this is drivable surface, not an object
  CellSize*        = ClusterRadius  ## uniform-grid bucket size

  ## Classification extents (half-extents in meters, LxWxH-ish via bounding box).
  VehicleMaxH* = 2.2f
  VehicleMaxW* = 2.5f
  VehicleMaxL* = 5.5f
  PedesMaxH*   = 2.0f
  PedesMaxW*   = 0.8f
  PedesMaxL*   = 0.8f

# ── uniform grid for O(n) neighbour lookup ───────────────────────────────────

type
  Grid = object
    c: Table[tuple[ix, iz: int], seq[int]]   ## cell → point indices

func key(p: Vec3): tuple[ix, iz: int] = ((p.x / CellSize).int, (p.z / CellSize).int)

func buildGrid(points: seq[Vec3]): Grid =
  for i, p in points:
    result.c.mgetOrPut(key(p), @[]).add i

func neighbours(g: Grid, p: Vec3): seq[int] =
  let (cx, cz) = key(p)
  for dx in -1 .. 1:
    for dz in -1 .. 1:
      let cell = (cx + dx, cz + dz)
      if cell in g.c:
        result.add g.c[cell]

# ── Euclidean clustering (region query via the grid) ─────────────────────────

proc clusterize*(points: seq[Vec3]): seq[seq[int]] =
  ## Returns clusters as lists of point indices. O(n) average via the grid.
  if points.len == 0: return
  let grid = buildGrid(points)
  var visited = newSeq[bool](points.len)
  var cluster = newSeq[int]()

  proc expand(start: int) =
    cluster.setLen(0)
    var seed = @[start]
    while seed.len > 0:
      let idx = seed.pop
      if visited[idx]: continue
      visited[idx] = true
      cluster.add idx
      for n in grid.neighbours(points[idx]):
        if not visited[n]:
          let dx = points[n].x - points[idx].x
          let dz = points[n].z - points[idx].z
          if dx * dx + dz * dz <= ClusterRadius * ClusterRadius:
            seed.add n

  for i in 0 ..< points.len:
    if not visited[i]:
      expand(i)
      if cluster.len >= ClusterMinPts:
        result.add cluster

# ── classification ────────────────────────────────────────────────────────────

func classify(minP, maxP: Vec3): ObjectKind =
  let w = maxP.x - minP.x
  let h = maxP.y - minP.y
  let l = maxP.z - minP.z
  if   h <= PedesMaxH and w <= PedesMaxW and l <= PedesMaxL: okPedestrian
  elif h <= VehicleMaxH and w <= VehicleMaxW and l <= VehicleMaxL: okVehicle
  elif h <= PedesMaxH and w <= PedesMaxW and l <= 2.0f: okCyclist
  else: okUnknown

# ── public API ────────────────────────────────────────────────────────────────

proc perceive*(pc: PointCloud, egoSpeedKmh: float32): WorldModel =
  ## Full pipeline: filter ground → cluster → classify → world model.
  var above: seq[Vec3]
  var idxMap: seq[int]   ## above[i] was pc.points[idxMap[i]]
  for i, p in pc.points:
    if p.y > GroundY:
      above.add p
      idxMap.add i

  result.stamp = pc.stamp
  result.egoSpeedKmh = egoSpeedKmh
  result.objects = newSeq[DetectedObject]()

  for c in clusterize(above):
    var minP, maxP: Vec3
    minP = above[c[0]]; maxP = above[c[0]]
    for idx in c:
      let p = above[idx]
      minP.x = min(minP.x, p.x); minP.y = min(minP.y, p.y); minP.z = min(minP.z, p.z)
      maxP.x = max(maxP.x, p.x); maxP.y = max(maxP.y, p.y); maxP.z = max(maxP.z, p.z)
    let centroid = vec3((minP.x + maxP.x) * 0.5f, (minP.y + maxP.y) * 0.5f,
                        (minP.z + maxP.z) * 0.5f)
    var obj = DetectedObject(
      kind: classify(minP, maxP),
      position: centroid,
      confidence: min(1.0f, c.len.float32 / 20.0f),
      points: c.len,
      id: -1
    )
    result.objects.add obj
