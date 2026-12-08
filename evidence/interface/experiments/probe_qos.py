#!/usr/bin/env python3
"""诊断：持续 spin 并统计 nav_node 的 cmd_vel（含非零帧与幅值）。"""
import math, sys
import rclpy
from rclpy.node import Node
from geometry_msgs.msg import Twist

class P(Node):
    def __init__(self):
        super().__init__('probe_qos')
        self.n = 0; self.nz = 0; self.max_v = 0.0; self.max_w = 0.0
        self.create_subscription(Twist, 'cmd_vel', self.a, 10)
        self.create_timer(1.0, self.report)
    def a(self, m):
        self.n += 1
        if abs(m.linear.x) > 1e-9 or abs(m.linear.y) > 1e-9 or abs(m.angular.z) > 1e-9:
            self.nz += 1
            self.max_v = max(self.max_v, math.hypot(m.linear.x, m.linear.y))
            self.max_w = max(self.max_w, abs(m.angular.z))
    def report(self):
        print(f'total={self.n} nonzero={self.nz} max_v={self.max_v:.3f} max_w={self.max_w:.3f}', flush=True)

rclpy.init(); p = P()
try: rclpy.spin(p)
except KeyboardInterrupt: pass
finally: rclpy.shutdown()
