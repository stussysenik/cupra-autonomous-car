## Cupra Autonomy Studio — main application.
## Nim + nimgl (GLFW + OpenGL + bundled IMGUI). Boots a real IMGUI desktop
## app with a sensor dashboard, live point-cloud viewport, CAN decode, and the
## driving-experience HUD prototype.
##
## Runs on a ThinkPad T480: OpenGL 2.1, no discrete GPU required, tiny binary.

import std / [times, strformat, math, tables]
import nimgl / [opengl, glfw]
import nimgl / [imgui, imgui/impl_glfw, imgui/impl_opengl]
import types, mathx, sensors_sim
import core / [ai_types, perception, planning]
import ui / hud

## nimgl's bundled ImGui binding doesn't wrap these two content-region procs,
## but cimgui.so exports them. The binding loads cimgui.so at runtime via dlopen
## (dynlib pragma), so these must use the same pragma — a plain importc would
## try to link at compile time and fail. They return the usable area of the
## current window excluding the title bar and padding.
const cimguiDll = when defined(windows): "cimgui.dll"
              elif defined(macosx): "cimgui.dylib"
              else: "cimgui.so"
proc igGetWindowContentRegionMinNonUDT*(pOut: ptr ImVec2) {.importc: "igGetWindowContentRegionMin", dynlib: cimguiDll, cdecl, discardable.}
proc igGetWindowContentRegionMaxNonUDT*(pOut: ptr ImVec2) {.importc: "igGetWindowContentRegionMax", dynlib: cimguiDll, cdecl, discardable.}
proc igGetWindowContentRegionMin*(): ImVec2 = igGetWindowContentRegionMinNonUDT(result.addr)
proc igGetWindowContentRegionMax*(): ImVec2 = igGetWindowContentRegionMaxNonUDT(result.addr)

type
  Studio* = object
    window*: glfw.GLFWWindow

    ## Live sensor state (simulated — swap in real backends later)
    lidar*: SimLidar
    can*: SimCan
    gps*: SimGps
    imu*: SimImu

    cloud*: PointCloud
    lastCan*: CanFrame
    lastGps*: GpsFix
    lastImu*: ImuSample

    ## HUD
    hud*: HudState

    ## Applied AI — perception + planning (the "head of applied AI" core)
    world*: WorldModel
    plan*: Plan
    aiEnabled*: bool
    showAi*: bool
    egoPos*: Vec3

    ## UI state
    showLidar*: bool
    showCan*: bool
    showGps*: bool
    showImu*: bool
    showHud*: bool
    showDemo*: bool
    cloudScale*: float32
    frameCount*: int
    lastFpsTime*: float
    fps*: float32

    ## LiDAR viewport rect (screen px) captured during frame(), consumed
    ## during the GL render pass so the point cloud clips to its window.
    lidarViewEnabled*: bool
    lidarViewX*, lidarViewY*, lidarViewW*, lidarViewH*: float32

    running*: bool

# ── point-cloud renderer (immediate-mode GL, no shaders needed) ─────────────

proc drawCloud*(pc: PointCloud, scale: float32) =
  if pc.points.len == 0: return
  glPointSize(2.0)
  glBegin(GL_POINTS)
  for i in 0 ..< pc.points.len:
    let p = pc.points[i]
    let c = if i < pc.intensities.len: pc.intensities[i] else: 1.0f
    ## height tint: low = blue, high = red
    let t = clamp((p.y + 3.0f) / 6.0f, 0, 1)
    glColor3f(lerp(0.2f, 1.0f, t), lerp(0.4f, 0.2f, c), lerp(0.8f, 0.2f, t))
    glVertex3f(p.x * scale, p.y * scale, p.z * scale)
  glEnd()
  ## ground grid
  glColor4f(0.3f, 0.3f, 0.3f, 0.4f)
  glBegin(GL_LINES)
  for i in -10 .. 10:
    let f = float32(i) * 2.0f
    glVertex3f(f, -3.0f, -20.0f); glVertex3f(f, -3.0f, 20.0f)
    glVertex3f(-20.0f, -3.0f, f); glVertex3f(20.0f, -3.0f, f)
  glEnd()

# ── main loop ───────────────────────────────────────────────────────────────

proc initStudio*(s: var Studio) =
  s.lidar = initSimLidar()
  s.can   = initSimCan()
  s.gps   = initSimGps()
  s.imu   = initSimImu()
  s.showLidar = true
  s.showCan   = true
  s.showGps   = true
  s.showImu   = true
  s.showHud   = true
  s.cloudScale = 0.05f
  s.running   = true
  s.hud.speedKmh = 0
  s.hud.gear = 1
  s.hud.autonomousEngaged = false

  ## AI: a short demo route straight ahead + a few offset waypoints.
  s.showAi = true
  s.aiEnabled = false
  s.egoPos = vec3(0, 0, 0)
  s.plan = Plan(
    route: Route(name: "demo loop", waypoints: @[
      Waypoint(position: vec3(0, 0, 20),  targetSpeedKmh: 30),
      Waypoint(position: vec3(4, 0, 40),  targetSpeedKmh: 40),
      Waypoint(position: vec3(-3, 0, 60), targetSpeedKmh: 25),
      Waypoint(position: vec3(0, 0, 80),  targetSpeedKmh: 0),
    ])
  )

proc frame(s: var Studio) =
  let dt = 1.0f / 60.0f
  let stamps = getTime().toUnixFloat()

  ## tick all sim sensors
  s.lidar.tick(s.cloud, dt)
  s.can.tick(s.lastCan, dt)
  s.gps.tick(s.lastGps, dt)
  s.imu.tick(s.lastImu, dt)
  s.hud.speedKmh = float32((s.lastCan.data[0].uint32 or (s.lastCan.data[1].uint32 shl 8)).float32 / 100.0)

  ## applied AI tick: perceive the live cloud, then plan.
  s.world = perceive(s.cloud, s.hud.speedKmh)
  var intent: Intent
  if s.aiEnabled:
    intent = decide(s.world, s.plan, s.egoPos)
    s.hud.autonomousEngaged = true
    s.hud.steerAngle = intent.steerNorm * 30.0f
  else:
    s.hud.autonomousEngaged = false

  inc s.frameCount
  if stamps - s.lastFpsTime >= 1.0:
    s.fps = float32(s.frameCount) / float32(stamps - s.lastFpsTime)
    s.frameCount = 0
    s.lastFpsTime = stamps

  igBeginMainMenuBar()
  if igBeginMenu("Sensors"):
    discard igMenuItem("LiDAR", nil, s.showLidar, true)
    discard igMenuItem("CAN bus", nil, s.showCan, true)
    discard igMenuItem("GPS",    nil, s.showGps, true)
    discard igMenuItem("IMU",    nil, s.showImu, true)
    igEndMenu()
  if igBeginMenu("Driving"):
    discard igMenuItem("HUD prototype", nil, s.showHud, true)
    discard igMenuItem("AI cockpit", nil, s.showAi, true)
    igEndMenu()
  discard igMenuItem("ImGui Demo", nil, s.showDemo, true)
  igEndMainMenuBar()

  if s.showHud:
    igSetNextWindowPos(ImVec2(x: 10, y: 30), FirstUseEver)
    igSetNextWindowSize(ImVec2(x: 540, y: 320), FirstUseEver)
    if igBegin("Driving Experience HUD", s.showHud.addr):
      let reason = if s.aiEnabled: "AI engaged" else: "manual"
      renderHud(8.0f, 36.0f, 520.0f, s.hud.speedKmh, s.hud.autonomousEngaged,
                reason, s.world, s.plan)
    igEnd()

  if s.showAi:
    igSetNextWindowPos(ImVec2(x: 10, y: 260), FirstUseEver)
    igSetNextWindowSize(ImVec2(x: 320, y: 240), FirstUseEver)
    if igBegin("AI cockpit", s.showAi.addr):
      igText("PERCEPTION")
      igText(&" objects detected: {s.world.objects.len}")
      var kcounts: array[ObjectKind, int]
      for o in s.world.objects: inc kcounts[o.kind]
      igText(&"   vehicles={kcounts[okVehicle]}  pedestrians={kcounts[okPedestrian]}")
      igSeparator()
      igText("PLANNING")
      igText(&" route: {s.plan.route.name}  wp {s.plan.progress}/{s.plan.route.waypoints.len}")
      let planStatus = if s.plan.finished: "complete" else: "active"
      igText(&" status: {planStatus}")
      var en = s.aiEnabled
      if igCheckbox("Engage autonomy", en.addr):
        s.aiEnabled = en
      if s.aiEnabled:
        igTextColored(ImVec4(x: 0.2f, y: 0.8f, z: 1, w: 1), "AI DRIVING")
    igEnd()

  if s.showLidar:
    igSetNextWindowPos(ImVec2(x: 340, y: 30), FirstUseEver)
    igSetNextWindowSize(ImVec2(x: 640, y: 480), FirstUseEver)
    if igBegin("LiDAR Point Cloud", s.showLidar.addr):
      igSliderFloat("scale", s.cloudScale.addr, 0.01f, 0.2f, "%.3f")
      igText(&"points: {s.cloud.points.len}  stamp: {s.cloud.stamp.int}")
      ## capture the content region rect for the GL render pass
      var min, max, wpos: ImVec2
      igGetWindowContentRegionMinNonUDT(min.addr)
      igGetWindowContentRegionMaxNonUDT(max.addr)
      igGetWindowPosNonUDT(wpos.addr)
      s.lidarViewX = wpos.x + min.x
      s.lidarViewY = wpos.y + min.y
      s.lidarViewW = max.x - min.x
      s.lidarViewH = max.y - min.y
      s.lidarViewEnabled = s.lidarViewW > 1 and s.lidarViewH > 1
    igEnd()

  if s.showCan:
    igSetNextWindowPos(ImVec2(x: 10, y: 260), FirstUseEver)
    igSetNextWindowSize(ImVec2(x: 320, y: 200), FirstUseEver)
    if igBegin("CAN / CAN-FD", s.showCan.addr):
      let f = s.lastCan
      igText(&"ID: 0x{f.id:X}  DLC: {f.dlc}  bus: {f.bus}")
      igText(&"data: {f.data[0]:02X} {f.data[1]:02X} {f.data[2]:02X} {f.data[3]:02X} " &
             &"{f.data[4]:02X} {f.data[5]:02X} {f.data[6]:02X} {f.data[7]:02X}")
      let spd = (f.data[0].uint32 or (f.data[1].uint32 shl 8)).float32 / 100.0f
      igText(&"decoded wheel-speed: {spd:0.2f} km/h")
    igEnd()

  if s.showGps:
    igSetNextWindowPos(ImVec2(x: 10, y: 470), FirstUseEver)
    igSetNextWindowSize(ImVec2(x: 320, y: 120), FirstUseEver)
    if igBegin("GPS / GNSS", s.showGps.addr):
      igText(&"lat: {s.lastGps.lat:.6f}")
      igText(&"lon: {s.lastGps.lon:.6f}")
      igText(&"alt: {s.lastGps.alt:.1f} m   HDOP: {s.lastGps.hdop:.1f}")
    igEnd()

  if s.showImu:
    igSetNextWindowPos(ImVec2(x: 340, y: 520), FirstUseEver)
    igSetNextWindowSize(ImVec2(x: 320, y: 140), FirstUseEver)
    if igBegin("IMU", s.showImu.addr):
      igText(&"accel: {s.lastImu.accel.x:.2f} {s.lastImu.accel.y:.2f} {s.lastImu.accel.z:.2f}")
      igText(&"gyro:  {s.lastImu.gyro.x:.3f} {s.lastImu.gyro.y:.3f} {s.lastImu.gyro.z:.3f}")
    igEnd()

  if s.showDemo:
    igShowDemoWindow(s.showDemo.addr)

proc run*(s: var Studio) =
  ## Boot GLFW + GL + nimgl-ImGui, run the main loop.
  doAssert glfwInit()

  glfwWindowHint(GLFWContextVersionMajor, 2)
  glfwWindowHint(GLFWContextVersionMinor, 1)
  glfwWindowHint(GLFWResizable, 1)
  glfwWindowHint(GLFWVisible, 1)

  s.window = glfwCreateWindow(1280, 720, "Cupra Autonomy Studio v0.0.1")
  doAssert s.window != nil
  s.window.makeContextCurrent()
  doAssert glInit()

  let ctx = igCreateContext(nil)
  doAssert ctx != nil
  discard igGlfwInitForOpenGL(s.window, true)
  discard igOpenGL3Init()

  s.initStudio()

  while s.window.windowShouldClose == false and s.running:
    glfwPollEvents()

    ## ESC to quit
    if s.window.getKey(GLFWKey.Escape.int32) == GLFWPress:
      s.running = false

    igOpenGL3NewFrame()
    igGlfwNewFrame()
    igNewFrame()

    s.frame()

    igRender()
    var w, h: int32
    s.window.getFramebufferSize(w.addr, h.addr)
    glViewport(0, 0, w, h)
    glClearColor(0.08f, 0.08f, 0.10f, 1)
    glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT)

    ## draw the point cloud clipped into the LiDAR window's content region.
    ## GL viewport/scissor origin is bottom-left; ImGui rect is top-left, so
    ## we flip Y by the framebuffer height.
    if s.showLidar and s.lidarViewEnabled:
      let vx = int32(s.lidarViewX)
      let vh = int32(s.lidarViewH)
      let vy = int32(h.float32 - s.lidarViewY - s.lidarViewH)
      let vw = int32(s.lidarViewW)
      glEnable(GL_SCISSOR_TEST)
      glViewport(vx, vy, vw, vh)
      glScissor(vx, vy, vw, vh)
      glMatrixMode(GL_PROJECTION); glLoadIdentity()
      let aspect = if vh > 0: vw.float32 / vh.float32 else: 1.0f
      perspective(60.0f, aspect, 0.1f, 200.0f)
      glMatrixMode(GL_MODELVIEW); glLoadIdentity()
      glTranslatef(0, 0, -15)
      glRotatef(20, 1, 0, 0)
      drawCloud(s.cloud, s.cloudScale)
      glDisable(GL_SCISSOR_TEST)
      ## restore full framebuffer viewport for the ImGui pass
      glViewport(0, 0, w, h)

    igOpenGL3RenderDrawData(igGetDrawData())
    s.window.swapBuffers()

  igOpenGL3Shutdown()
  igGlfwShutdown()
  igDestroyContext(ctx)
  s.window.destroyWindow()
  glfwTerminate()

proc main*() =
  var s: Studio
  s.run()

when isMainModule:
  main()
