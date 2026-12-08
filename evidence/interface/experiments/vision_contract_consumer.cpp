// 视觉契约消费者实验：用 diesel_interfaces@9235f49 generated/msg 定义的最小 C++ 消费者，
// 逐条检查一个 WorldSnapshot 是否满足 protocol/vision.yaml 的语义要求。
// 注意：仓库自带的 .msg 无法直接 rosidl 生成（见 contract_findings.md F-07），
// 本实验用 ABI 等价的 uint8 替换 TargetClass/ObservationSource/TrackState 三个枚举字段。
#include <cmath>
#include <cstdio>
#include <string>

#include "diesel_interfaces/msg/world_snapshot.hpp"
#include "diesel_interfaces/msg/gimbal_command.hpp"

using diesel_interfaces::msg::GimbalCommand;
using diesel_interfaces::msg::WorldSnapshot;

namespace {

struct Reject {
  std::string code;
  std::string detail;
};



// 返回 0 表示接受，返回拒绝码表示拒绝。规则逐条对应 vision.yaml 的字段 doc。
Reject validate(const WorldSnapshot& snapshot, double now_unix_s, double max_age_s) {
  const double stamp = static_cast<double>(snapshot.stamp.sec) +
                       static_cast<double>(snapshot.stamp.nanosec) * 1e-9;
  if (snapshot.stamp.sec == 0 && snapshot.stamp.nanosec == 0) {
    return {"STAMP_MISSING", "stamp 全零：vision.yaml 要求绝对时间，缺失即无效"};
  }
  if (snapshot.stamp.nanosec >= 1000000000u) {
    return {"STAMP_MALFORMED", "nanosec >= 1e9"};
  }
  if (snapshot.frame_id.empty()) {
    return {"FRAME_ID_MISSING", "frame_id 空串：msg 注释「未知时不得填空串」"};
  }
  if (snapshot.frame_id != "map") {
    return {"FRAME_ID_WRONG", "frame_id=" + snapshot.frame_id + "，世界系必须是 REP-105 map"};
  }
  if (stamp > now_unix_s + 1e-3) {
    return {"CLOCK_BACKWARD", "stamp 在未来"};
  }
  if (now_unix_s - stamp > max_age_s) {
    return {"STALE", "超龄 " + std::to_string(now_unix_s - stamp) + "s"};
  }
  for (const auto& track : snapshot.tracks) {
    if (track.id == 255) {
      return {"TRACK_ID_INVALID", "255 保留为无效轨迹"};
    }
    if (!std::isfinite(track.confidence) || track.confidence < 0.0f || track.confidence > 1.0f) {
      return {"CONFIDENCE_RANGE", "confidence 不在 [0,1]"};
    }
    // NaN 是契约里的「不可观测」表示，允许；但全零 = 伪精确原点，契约禁止。
    if (!std::isfinite(track.xyz_world[0]) && !std::isfinite(track.xyz_world[1]) &&
        !std::isfinite(track.xyz_world[2])) {
      continue;  // 合法的「从未解算到世界系」
    }
    if (track.xyz_world[0] == 0.0f && track.xyz_world[1] == 0.0f && track.xyz_world[2] == 0.0f) {
      return {"XYZ_PSEUDO_ORIGIN", "xyz_world 全 0 冒充有效：契约禁止填 0"};
    }
    if (track.age_s < 0.0f) {
      return {"AGE_NEGATIVE", "age_s 负值"};
    }
  }
  return {};
}

Reject validate_command(const GimbalCommand& command, double now_unix_s, double max_age_s) {
  const double stamp = static_cast<double>(command.stamp.sec) +
                       static_cast<double>(command.stamp.nanosec) * 1e-9;
  if (!command.valid) {
    return {"COMMAND_INVALID", "valid=false：链路侧必须撤销控制"};
  }
  if (command.frame_id != "gimbal") {
    return {"COMMAND_FRAME", "frame_id 必须是 gimbal，实际 " + command.frame_id};
  }
  if (!std::isfinite(command.yaw) || !std::isfinite(command.pitch)) {
    return {"COMMAND_NONFINITE", "yaw/pitch 非有限"};
  }
  if (now_unix_s - stamp > max_age_s) {
    return {"COMMAND_STALE", "指令年龄超限（freshness.max_command_age_s=0.055）"};
  }
  return {};
}

}  // namespace

int main() {
  const double now = 1765000000.0;
  const double max_age = 0.060;
  int failures = 0;

  auto check = [&](const char* name, const WorldSnapshot& snapshot, const char* expect_code) {
    const Reject reject = validate(snapshot, now, max_age);
    const bool ok = (reject.code == expect_code);
    if (!ok) ++failures;
    std::printf("%-28s expect=%-18s got=%-18s %s %s\n", name,
                expect_code[0] ? expect_code : "ACCEPTED",
                reject.code.empty() ? "ACCEPTED" : reject.code.c_str(),
                ok ? "PASS" : "FAIL", reject.detail.c_str());
  };

  auto make_snapshot = [](const std::string& frame_id, int32_t sec, uint32_t nanosec) {
    WorldSnapshot snapshot;
    snapshot.stamp.sec = sec;
    snapshot.stamp.nanosec = nanosec;
    snapshot.frame_id = frame_id;
    diesel_interfaces::msg::TrackedTarget track;
    track.id = 3;
    track.target_class = 0;  // Armor
    track.xyz_world = {1.5f, 2.0f, 0.2f};
    track.velocity_world = {0.0f, 0.0f, 0.0f};
    track.armor_id = 1;
    track.confidence = 0.9f;
    track.age_s = 0.4f;
    track.missed_frames = 0;
    track.state = 2;  // Tracking
    snapshot.tracks.push_back(track);
    return snapshot;
  };

  check("normal", make_snapshot("map", 1765000000, 0), "");

  // 跨仓形态不一致：后端 world_snapshot.cpp 产出的 SnapshotTrack 没有 id/age_s/missed_frames，
  // 且 stamp_s 是「主机单调秒」。这里模拟"后端产物 + 最朴素的适配（stamp_s 直接填进 .stamp.sec）"。
  {
    WorldSnapshot adapted = make_snapshot("map", 50, 0); // 50 秒单调秒
    check("backend_monotonic_stamp_adapted", adapted, "STALE");
  }
  {
    WorldSnapshot adapted = make_snapshot("map", 1765000000, 0);
    adapted.tracks[0].id = 0;         // 后端无 id 字段，默认 0
    adapted.tracks[0].age_s = 0.0f;   // 后端无 age_s 字段，默认 0
    check("backend_track_defaults_zero", adapted, "");
  }
  check("stamp_zero", make_snapshot("map", 0, 0), "STAMP_MISSING");
  check("stamp_nanosec_bad", make_snapshot("map", 1765000000, 1000000000u), "STAMP_MALFORMED");
  check("frame_id_empty", make_snapshot("", 1765000000, 0), "FRAME_ID_MISSING");
  check("frame_id_camera", make_snapshot("camera_optical", 1765000000, 0), "FRAME_ID_WRONG");
  check("stamp_future", make_snapshot("map", 1765000010, 0), "CLOCK_BACKWARD");
  check("stamp_stale", make_snapshot("map", 1764999990, 0), "STALE");

  {
    auto snapshot = make_snapshot("map", 1765000000, 0);
    snapshot.tracks[0].id = 255;
    check("track_id_255", snapshot, "TRACK_ID_INVALID");
  }
  {
    auto snapshot = make_snapshot("map", 1765000000, 0);
    snapshot.tracks[0].confidence = 1.5f;
    check("confidence_out_of_range", snapshot, "CONFIDENCE_RANGE");
  }
  {
    auto snapshot = make_snapshot("map", 1765000000, 0);
    snapshot.tracks[0].xyz_world = {0.0f, 0.0f, 0.0f};
    check("xyz_pseudo_origin", snapshot, "XYZ_PSEUDO_ORIGIN");
  }
  {
    auto snapshot = make_snapshot("map", 1765000000, 0);
    const float nan = std::nanf("");
    snapshot.tracks[0].xyz_world = {nan, nan, nan};
    check("xyz_nan_unobservable", snapshot, "");
  }

  // 指令侧：契约要求每帧都带 stamp/frame_id，过期即撤销。
  auto check_command = [&](const char* name, const GimbalCommand& command, const char* expect) {
    const Reject reject = validate_command(command, now, 0.055);
    const bool ok = (reject.code == expect);
    if (!ok) ++failures;
    std::printf("%-28s expect=%-18s got=%-18s %s %s\n", name, expect[0] ? expect : "ACCEPTED",
                reject.code.empty() ? "ACCEPTED" : reject.code.c_str(), ok ? "PASS" : "FAIL",
                reject.detail.c_str());
  };
  auto make_command = [] {
    GimbalCommand command;
    command.stamp.sec = 1765000000;
    command.frame_id = "gimbal";
    command.yaw = 0.1f;
    command.pitch = -0.05f;
    command.distance_m = 3.0f;
    command.target_id = 3;
    command.valid = true;
    return command;
  };
  check_command("command_normal", make_command(), "");
  {
    auto command = make_command();
    command.stamp.sec = 1764999990;
    check_command("command_stale", command, "COMMAND_STALE");
  }
  {
    auto command = make_command();
    command.frame_id = "gimbal_link";  // 常见的「自己起个名字」
    check_command("command_frame_wrong", command, "COMMAND_FRAME");
  }
  {
    auto command = make_command();
    command.valid = false;
    check_command("command_invalid", command, "COMMAND_INVALID");
  }

  std::printf("\n%d case(s) failed\n", failures);
  return failures == 0 ? 0 : 1;
}
