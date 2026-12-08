#!/usr/bin/env python3
"""导航接口实验 A：向 diesel_navigation/nav_node 发多样化的 goal_pose，观察它是否识别无效输入。

被测：diesel_navigation@66c2e5a ros/nav_node.cpp（真实二进制，install 前缀直跑）
输入：nav_pose_emitter.py 提供 map(transient_local) + odom

场景（每个 3 s，阶段内持续重发同一目标，因为 nav_node 在到达/失败后会清 has_goal_）：
  normal         frame_id=map，stamp=now              —— 期望：接受并跟踪
  frame_wrong    frame_id=odom                        —— 期望：拒绝
  stamp_zero     stamp 全零                           —— 期望：拒绝（或至少计时不当真）
  stamp_backward stamp 比上一帧早 10 s                —— 期望：拒绝
  nan_goal       position 为 NaN                      —— 期望：拒绝
  far_goal       50 m 外                              —— 期望：接受但不可达

同时订阅 cmd_vel（depth 10 / RELIABLE，与 nav_node 发布端一致），统计非零速度帧。
"""
import math
import sys

import rclpy
from geometry_msgs.msg import PoseStamped, Twist
from rclpy.node import Node

STAGE_TICKS = 30          # 3 s @10 Hz
WARMUP_TICKS = 20         # 2 s 预热，等 map/odom/goal 三路 DDS 匹配


class Probe(Node):
    def __init__(self):
        super().__init__("nav_goal_probe")
        self.inf_x_seen = 0
        self.pub = self.create_publisher(PoseStamped, "goal_pose", 1)
        self.cmd = []
        self.create_subscription(Twist, "cmd_vel", self.on_cmd, 10)
        self.stage = 0
        self.ticks = 0
        self.create_timer(0.1, self.tick)
        self.stages = ["normal", "frame_wrong", "stamp_zero", "stamp_backward", "nan_goal",
                       "far_goal", "nan_yaw_pose"]

    def on_cmd(self, msg: Twist):
        # 记录「非法速度指令」：NaN/Inf 一旦出现就说明上游非法位姿穿透到了执行层
        vals = (msg.linear.x, msg.linear.y, msg.angular.z)
        if any(math.isnan(v) or math.isinf(v) for v in vals):
            self.inf_x_seen += 1
        self.cmd.append(vals)

    def make(self, frame, x=1.0, y=0.0, yaw=0.0, stamp="now"):
        goal = PoseStamped()
        goal.header.frame_id = frame
        if stamp == "now":
            goal.header.stamp = self.get_clock().now().to_msg()
        elif stamp == "zero":
            goal.header.stamp.sec = 0
            goal.header.stamp.nanosec = 0
        else:
            goal.header.stamp = stamp
        goal.pose.position.x = float(x)
        goal.pose.position.y = float(y)
        goal.pose.orientation.w = math.cos(yaw / 2.0)
        goal.pose.orientation.z = math.sin(yaw / 2.0)
        return goal

    def tick(self):
        self.ticks += 1
        if self.ticks <= WARMUP_TICKS:
            return
        name = self.stages[min(self.stage, len(self.stages) - 1)]
        now = self.get_clock().now().to_msg()
        if name == "normal":
            msg = self.make("map", 1.0, 0.0, 0.0, now)
        elif name == "frame_wrong":
            msg = self.make("odom", 1.5, 0.0, 0.0, now)
        elif name == "stamp_zero":
            msg = self.make("map", 2.0, 0.0, 0.0, "zero")
        elif name == "stamp_backward":
            old = self.get_clock().now().to_msg()
            old.sec -= 10
            msg = self.make("map", 2.5, 0.0, 0.0, old)
        elif name == "nan_goal":
            msg = self.make("map", float("nan"), 0.0, 0.0, now)
        elif name == "far_goal":
            msg = self.make("map", 50.0, 0.0, 0.0, now)
        else:
            # 最后一个阶段：goal 本身合法，但 odom 的 yaw 被 emitter 换成 NaN（由 --nan-yaw-after 触发）
            msg = self.make("map", 3.0, 0.0, 0.0, now)
        self.pub.publish(msg)
        if self.ticks % STAGE_TICKS == 0:
            i0 = (self.ticks - STAGE_TICKS) * 0  # 统计量按区间切
            new = self.cmd
            self.cmd = []
            nonzero = [c for c in new if any(abs(v) > 1e-9 for v in c)]
            mv = max((math.hypot(c[0], c[1]) for c in nonzero), default=0.0)
            bad = self.inf_x_seen
            self.inf_x_seen = 0
            print(f"{name:16s} cmd_vel={len(new):3d} 非零={len(nonzero):3d} max_v={mv:.2f} "
                  f"NaN/Inf={bad:3d}  "
                  f"{'ACCEPTED(有非零 cmd_vel)' if nonzero else 'IGNORED(仅零速或静默)'}", flush=True)
            self.stage += 1
            if self.stage >= len(self.stages):
                print("结束", flush=True)
                rclpy.shutdown()


def main():
    rclpy.init()
    node = Probe()
    try:
        rclpy.spin(node)
    except (KeyboardInterrupt, rclpy.executors.ExternalShutdownException):
        pass
    finally:
        node.destroy_node()
        if rclpy.ok():
            rclpy.shutdown()


if __name__ == "__main__":
    main()
