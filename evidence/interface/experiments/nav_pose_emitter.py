#!/usr/bin/env python3
"""给 nav_node 喂 map / odom，模拟定位正常。参数可关掉 odom 以验证「定位失效」路径。"""
import math
import sys

import rclpy
from nav_msgs.msg import OccupancyGrid, Odometry
from rclpy.node import Node
from rclpy.qos import DurabilityPolicy, HistoryPolicy, QoSProfile, ReliabilityPolicy


class Emitter(Node):
    def __init__(self, feed_odom: bool, odom_frame: str, odom_stamp_offset_s: float,
                 nan_yaw_after_s: float = -1.0, stop_after_s: float = -1.0):
        super().__init__("nav_pose_emitter")
        self.feed_odom = feed_odom
        self.odom_frame = odom_frame
        self.offset = odom_stamp_offset_s
        self.nan_yaw_after_s = nan_yaw_after_s
        # stop_after_s > 0：跑到该秒数后彻底停发 odom（模拟「定位先好后挂」）。
        # 用来暴露 nav_node 的 has_pose_ 一旦为真就永不复位的问题。
        self.stop_after_s = stop_after_s
        self.odom_stopped = False
        self.elapsed = 0.0
        map_qos = QoSProfile(depth=1, reliability=ReliabilityPolicy.RELIABLE,
                             durability=DurabilityPolicy.TRANSIENT_LOCAL,
                             history=HistoryPolicy.KEEP_LAST)
        self.map_pub = self.create_publisher(OccupancyGrid, "map", map_qos)
        self.odom_pub = self.create_publisher(Odometry, "odom", 10)
        self.t = 0.0
        self.create_timer(0.05, self.tick)
        self.sent_map = False

    def tick(self):
        if not self.sent_map:
            grid = OccupancyGrid()
            grid.header.frame_id = "map"
            grid.info.width = 120
            grid.info.height = 80
            grid.info.resolution = 0.1
            grid.info.origin.orientation.w = 1.0
            grid.data = [0] * (120 * 80)
            self.map_pub.publish(grid)
            self.sent_map = True
        if not self.feed_odom:
            return
        if self.stop_after_s >= 0.0 and self.elapsed > self.stop_after_s:
            if not self.odom_stopped:
                self.get_logger().warn(
                    "定位失效注入：停止发布 odom（t=%.2fs），之后 nav_node 仍按旧位姿行驶" % self.elapsed)
                self.odom_stopped = True
            return
        self.t += 0.05
        odom = Odometry()
        odom.header.frame_id = self.odom_frame
        odom.child_frame_id = "base_footprint"
        sec, nsec = divmod(int((self.get_clock().now().nanoseconds) + self.offset * 1e9), 10**9)
        odom.header.stamp.sec = sec
        odom.header.stamp.nanosec = nsec
        odom.pose.pose.position.x = 0.2 * self.t
        odom.pose.pose.orientation.w = math.cos(0.1 * self.t / 2)
        odom.pose.pose.orientation.z = math.sin(0.1 * self.t / 2)
        self.elapsed += 0.05
        if self.nan_yaw_after_s >= 0.0 and self.elapsed > self.nan_yaw_after_s:
            # 非法位姿：四元数全部 NaN（定位输出损坏时的最坏情况）
            odom.pose.pose.orientation.w = float("nan")
            odom.pose.pose.orientation.z = float("nan")
        self.odom_pub.publish(odom)


def main():
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--no-odom", action="store_true")
    parser.add_argument("--odom-frame", default="map")
    parser.add_argument("--odom-stamp-offset", type=float, default=0.0)
    parser.add_argument("--nan-yaw-after", type=float, default=-1.0)
    parser.add_argument("--stop-after", type=float, default=-1.0,
                        help="秒；到点后停止发布 odom，模拟定位中途失效")
    args, _ = parser.parse_known_args()
    rclpy.init()
    node = Emitter(not args.no_odom, args.odom_frame, args.odom_stamp_offset, args.nan_yaw_after,
                   args.stop_after)
    try:
        rclpy.spin(node)
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == "__main__":
    main()
