## Manim animation generator.
## Emits clean Python scripts (Manim Community scenes) that visualize the
## autonomy stack: the driving corridor with detected objects, the perception
## clustering pipeline, and route planning. Run the output with `manim -pqh`.
##
## Part of the "full manim useful generations" comms pipeline: describe the
## scene in Nim, ship an animation for talks / docs / investor demos.

import std / [strformat, sequtils, strutils]

type
  AnimKind* = enum
    akCorridor     ## top-down corridor with detected objects
    akPerception   ## point cloud → clusters → classified objects
    akPlanning     ## route waypoints + pure-pursuit path

  ManimScene* = object
    name*: string        ## class name (PascalCase)
    title*: string
    kind*: AnimKind
    objects*: seq[tuple[x, z: float64; label: string; color: string]]
    waypoints*: seq[tuple[x, z: float64; label: string]]

func pyColor(c: string): string = "\"" & c & "\""

func emitCorridor*(s: ManimScene): string =
  result.add &"""from manim import *
import numpy as np

class {s.name}(Scene):
    def construct(self):
        self.camera.background_color = "#0d0d10"
        title = Title("{s.title}")
        self.add(title)

        # road corridor
        road = Rectangle(width=6, height=16, fill_opacity=0.15,
                         fill_color=GRAY, stroke_color=GRAY).shift(UP*2)
        self.add(road)
        # lane lines
        for dx in [-1.5, 0, 1.5]:
            line = DashedLine(start=DOWN*6 + RIGHT*dx, end=UP*6 + RIGHT*dx,
                              color=DARK_GRAY)
            self.add(line)

        # ego car
        ego = Triangle(color="#00c8ff", fill_opacity=1).scale(0.5).shift(DOWN*4)
        ego_label = Text("ego", font_size=18, color="#00c8ff").next_to(ego, DOWN)
        self.add(ego, ego_label)

        # detected objects
        objs = VGroup()
"""
  for o in s.objects:
    let col = o.color
    result.add &"""        p = Circle(radius=0.3, color={pyColor(col)}, fill_opacity=0.8)
        p.shift(RIGHT*{o.x} + UP*{o.z})
        l = Text("{o.label}", font_size=16, color={pyColor(col)}).next_to(p, UP)
        objs.add(VGroup(p, l))
"""
  result.add &"""
        self.play(FadeIn(objs, lag_ratio=0.15), run_time=1.5)

        # radar sweep
        sweep = AnnularSector(inner_radius=0, outer_radius=8,
                              angle=PI/3, start_angle=-PI/6,
                              color="#00c8ff", fill_opacity=0.08,
                              stroke_opacity=0.3).shift(DOWN*4)
        self.play(Rotating(sweep, radians=PI, about_point=sweep.get_center(),
                           run_time=2, rate_func=linear))
        self.wait(1)
"""

func emitPerception*(s: ManimScene): string =
  result.add &"""from manim import *
import numpy as np

class {s.name}(Scene):
    def construct(self):
        self.camera.background_color = "#0d0d10"
        title = Title("{s.title}")
        self.add(title)

        # raw points
        np.random.seed(42)
        raw = VGroup(*[
            Dot(point=[np.random.uniform(-5,5), np.random.uniform(-3,3), 0],
                color=GRAY, radius=0.04)
            for _ in range(120)
        ])
        self.add(raw)
        self.wait(0.5)

        # cluster highlight rings
        rings = VGroup()
"""
  for o in s.objects:
    result.add &"""        ring = Circle(radius=1.2, color={pyColor(o.color)},
                         stroke_width=2).shift(RIGHT*{o.x} + UP*{o.z})
        rings.add(ring)
"""
  result.add &"""
        self.play(raw.animate.set_opacity(0.3), FadeIn(rings), run_time=1)

        # classified labels
        labels = VGroup()
"""
  for o in s.objects:
    result.add &"""        lb = Text("{o.label}", font_size=20, color={pyColor(o.color)})
        lb.next_to([{o.x}, {o.z}, 0], UP)
        labels.add(lb)
"""
  result.add &"""
        self.play(Write(labels), run_time=1)
        self.wait(1)
"""

func emitPlanning*(s: ManimScene): string =
  result.add &"""from manim import *
import numpy as np

class {s.name}(Scene):
    def construct(self):
        self.camera.background_color = "#0d0d10"
        title = Title("{s.title}")
        self.add(title)

        # waypoints
        wps = VGroup()
        wp_dots = []
"""
  for i in 0 ..< s.waypoints.len:
    let w = s.waypoints[i]
    result.add &"""        d{i} = Dot(point=[{w.x}, {w.z}, 0], color="#32e678", radius=0.12)
        l{i} = Text("wp{i}", font_size=16, color="#32e678").next_to(d{i}, DR, buff=0.1)
        wps.add(d{i}, l{i})
        wp_dots.append(d{i})
"""
  result.add &"""
        self.play(FadeIn(wps, lag_ratio=0.2), run_time=1)

        # connect with planned path
        path = VMobject(color="#00c8ff")
        path.set_points_smoothly([[d.get_center()[0], d.get_center()[1], 0]
                                  for d in wp_dots])
        self.play(Create(path), run_time=1.5)

        # ego tracing the path
        ego = Triangle(color="#00c8ff", fill_opacity=1).scale(0.4)
        ego.move_to(wp_dots[0].get_center())
        self.add(ego)
        for d in wp_dots[1:]:
            self.play(ego.animate.move_to(d.get_center()), run_time=0.8)
        self.wait(1)
"""

func emit*(s: ManimScene): string =
  case s.kind
  of akCorridor:   emitCorridor(s)
  of akPerception: emitPerception(s)
  of akPlanning:   emitPlanning(s)

# ── convenience presets ───────────────────────────────────────────────────────

proc corridorScene*(title = "Driving Corridor"): ManimScene =
  ManimScene(name: "DrivingCorridor", title: title, kind: akCorridor,
    objects: @[
      (x: -1.0, z: 3.0, label: "vehicle", color: "#50a0ff"),
      (x: 1.5, z: 5.0, label: "vehicle", color: "#50a0ff"),
      (x: 0.3, z: 2.0, label: "pedestrian", color: "#32c8ff"),
      (x: -2.0, z: 6.5, label: "cyclist", color: "#32e68c"),
    ])

proc perceptionScene*(title = "Perception Pipeline"): ManimScene =
  ManimScene(name: "PerceptionPipeline", title: title, kind: akPerception,
    objects: @[
      (x: -2.0, z: 1.0, label: "vehicle", color: "#50a0ff"),
      (x: 2.0, z: -0.5, label: "pedestrian", color: "#32c8ff"),
      (x: 0.0, z: 2.0, label: "vehicle", color: "#50a0ff"),
    ])

proc planningScene*(title = "Route Planning"): ManimScene =
  ManimScene(name: "RoutePlanning", title: title, kind: akPlanning,
    waypoints: @[
      (x: 0.0, z: -3.0, label: "start"),
      (x: 1.5, z: 0.0, label: "wp1"),
      (x: -1.0, z: 3.0, label: "wp2"),
      (x: 0.0, z: 5.5, label: "goal"),
    ])
