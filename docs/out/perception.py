from manim import *
import numpy as np

class PerceptionPipeline(Scene):
    def construct(self):
        self.camera.background_color = "#0d0d10"
        title = Title("Perception Pipeline")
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
        ring = Circle(radius=1.2, color="#50a0ff",
                         stroke_width=2).shift(RIGHT*-2.0 + UP*1.0)
        rings.add(ring)
        ring = Circle(radius=1.2, color="#32c8ff",
                         stroke_width=2).shift(RIGHT*2.0 + UP*-0.5)
        rings.add(ring)
        ring = Circle(radius=1.2, color="#50a0ff",
                         stroke_width=2).shift(RIGHT*0.0 + UP*2.0)
        rings.add(ring)
        self.play(raw.animate.set_opacity(0.3), FadeIn(rings), run_time=1)

        # classified labels
        labels = VGroup()
        lb = Text("vehicle", font_size=20, color="#50a0ff")
        lb.next_to([-2.0, 1.0, 0], UP)
        labels.add(lb)
        lb = Text("pedestrian", font_size=20, color="#32c8ff")
        lb.next_to([2.0, -0.5, 0], UP)
        labels.add(lb)
        lb = Text("vehicle", font_size=20, color="#50a0ff")
        lb.next_to([0.0, 2.0, 0], UP)
        labels.add(lb)
        self.play(Write(labels), run_time=1)
        self.wait(1)
