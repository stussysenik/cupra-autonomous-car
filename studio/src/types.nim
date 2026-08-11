## Core value types shared across the studio.
## Data-oriented: plain structs, no methods, no hidden state.

type
  Vec3* = object
    x*, y*, z*: float32

  Quaternion* = object
    w*, x*, y*, z*: float32

  Pose* = object
    position*: Vec3
    orientation*: Quaternion

  Timestamp* = distinct int64   ## microseconds since epoch

  SensorKind* = enum
    skLidar
    skCamera
    skCan
    skGps
    skImu
    skUltrasonic

  PointCloud* = object
    points*: seq[Vec3]
    intensities*: seq[float32]
    stamp*: Timestamp

  CanFrame* = object
    id*: uint32
    dlc*: uint8
    data*: array[8, byte]
    stamp*: Timestamp
    bus*: uint8

  GpsFix* = object
    lat*, lon*, alt*: float64
    hdop*: float32
    fixQuality*: uint8
    stamp*: Timestamp

  ImuSample* = object
    accel*: Vec3     ## m/s^2
    gyro*: Vec3      ## rad/s
    stamp*: Timestamp

  HudState* = object
    speedKmh*: float32
    rpm*: float32
    gear*: int8
    steerAngle*: float32   ## degrees, + = right
    autonomousEngaged*: bool
    alerts*: seq[string]
