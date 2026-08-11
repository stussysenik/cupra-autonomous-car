from manim import *
import numpy as np

class RoutePlanning(Scene):
    def construct(self):
        self.camera.background_color = "#0d0d10"
        title = Title("Route Planning")
        self.add(title)

        # waypoints
        wps = VGroup()
        wp_dots = []
        d0 = Dot(point=[0.0, -3.0, 0], color="#32e678", radius=0.12)
        l0 = Text("wp0", font_size=16, color="#32e678").next_to(d0, DR, buff=0.1)
        wps.add(d0, l0)
        wp_dots.append(d0)
        d1 = Dot(point=[1.5, 0.0, 0], color="#32e678", radius=0.12)
        l1 = Text("wp1", font_size=16, color="#32e678").next_to(d1, DR, buff=0.1)
        wps.add(d1, l1)
        wp_dots.append(d1)
        d2 = Dot(point=[-1.0, 3.0, 0], color="#32e678", radius=0.12)
        l2 = Text("wp2", font_size=16, color="#32e678").next_to(d2, DR, buff=0.1)
        wps.add(d2, l2)
        wp_dots.append(d2)
        d3 = Dot(point=[0.0, 5.5, 0], color="#32e678", radius=0.12)
        l3 = Text("wp3", font_size=16, color="#32e678").next_to(d3, DR, buff=0.1)
        wps.add(d3, l3)
        wp_dots.append(d3)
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
