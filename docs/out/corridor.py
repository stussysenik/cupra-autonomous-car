from manim import *
import numpy as np

class DrivingCorridor(Scene):
    def construct(self):
        self.camera.background_color = "#0d0d10"
        title = Title("Driving Corridor")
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
        p = Circle(radius=0.3, color="#50a0ff", fill_opacity=0.8)
        p.shift(RIGHT*-1.0 + UP*3.0)
        l = Text("vehicle", font_size=16, color="#50a0ff").next_to(p, UP)
        objs.add(VGroup(p, l))
        p = Circle(radius=0.3, color="#50a0ff", fill_opacity=0.8)
        p.shift(RIGHT*1.5 + UP*5.0)
        l = Text("vehicle", font_size=16, color="#50a0ff").next_to(p, UP)
        objs.add(VGroup(p, l))
        p = Circle(radius=0.3, color="#32c8ff", fill_opacity=0.8)
        p.shift(RIGHT*0.3 + UP*2.0)
        l = Text("pedestrian", font_size=16, color="#32c8ff").next_to(p, UP)
        objs.add(VGroup(p, l))
        p = Circle(radius=0.3, color="#32e68c", fill_opacity=0.8)
        p.shift(RIGHT*-2.0 + UP*6.5)
        l = Text("cyclist", font_size=16, color="#32e68c").next_to(p, UP)
        objs.add(VGroup(p, l))
        self.play(FadeIn(objs, lag_ratio=0.15), run_time=1.5)

        # radar sweep
        sweep = AnnularSector(inner_radius=0, outer_radius=8,
                              angle=PI/3, start_angle=-PI/6,
                              color="#00c8ff", fill_opacity=0.08,
                              stroke_opacity=0.3).shift(DOWN*4)
        self.play(Rotating(sweep, radians=PI, about_point=sweep.get_center(),
                           run_time=2, rate_func=linear))
        self.wait(1)
