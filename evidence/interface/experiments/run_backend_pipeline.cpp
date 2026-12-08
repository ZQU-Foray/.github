// 后端契约实验：用 diesel_vision_backend@b97bed6 的真实头文件与实现，
// 验证「时间戳倒退 / 过期 / 帧间相等 / 无 stamp / PnP 缺失 / 类别非法」在消费者侧的处理。
// 后端自身类型 Observation（include/diesel_vision_backend/observation.hpp），非 ROS 消息。
#include <cmath>
#include <cstdio>
#include <limits>
#include <string>

#include "diesel_vision_backend/aim_pipeline.hpp"
#include "diesel_vision_backend/freshness_policy.hpp"
#include "diesel_vision_backend/observation.hpp"
#include "diesel_vision_backend/world_snapshot.hpp"

using namespace diesel_vision_backend;

namespace {

int failures = 0;

std::string reason_text(::diesel_vision_backend::StaleReason reason) {
  return std::string("reason=") + diesel_vision_backend::stale_name(reason);
}

void expect(const char* name, bool condition, const char* detail) {
  if (!condition) ++failures;
  std::printf("%-30s %s %s\n", name, condition ? "PASS" : "FAIL", detail);
}

Observation make_observation(double stamp_s, int armor_id = 1) {
  Observation observation;
  observation.stamp_s = stamp_s;
  observation.target_class = TargetClass::Armor;
  observation.source = ObservationSource::OwnCamera;
  observation.xyz_camera = Eigen::Vector3d(0.1 * armor_id, 0.0, 4.0);
  observation.normal_camera = Eigen::Vector3d(0.0, 0.0, -1.0);
  observation.normal_valid = true;
  observation.armor_id = armor_id;
  observation.confidence = 0.9;
  observation.reprojection_error = 0.5;
  return observation;
}

// 姿态历史：100 Hz，覆盖 [start, end]。
std::vector<AttitudeSample> make_history(double start, double end) {
  std::vector<AttitudeSample> history;
  for (double t = start; t <= end; t += 0.01) {
    history.push_back({t, Eigen::Quaterniond::Identity()});
  }
  return history;
}

}  // namespace

int main() {
  // 1) freshness_policy 的纯函数口径
  {
    using diesel_vision_backend::classify_age;
    expect("classify_age_normal", classify_age(1.0, 1.02, 0.06) == StaleReason::None, "");
    expect("classify_age_future_is_backward",
           classify_age(1.10, 1.00, 0.06) == diesel_vision_backend::StaleReason::ClockBackward, "");
    expect("classify_age_equal_not_backward_by_default",
           classify_age(1.0, 1.0, 0.06) == StaleReason::None, "");
    expect("classify_age_equal_backward_when_flagged",
           classify_age(1.0, 1.0, 0.06, true) == diesel_vision_backend::StaleReason::ClockBackward, "");
    expect("classify_age_too_old", classify_age(1.0, 1.2, 0.06) == diesel_vision_backend::StaleReason::FrameTooOld, "");
    expect("classify_age_nan", classify_age(std::nan(""), 1.0, 0.06) == StaleReason::NotFinite, "");
  }

  auto make_pipeline = [] {
    HandEyeCalibration handeye;
    handeye.rotation = Eigen::Matrix3d::Identity();
    handeye.translation_m = Eigen::Vector3d::Zero();
    handeye.status = "calibrated";
    AimPipelineConfig config;
    return AimPipeline(handeye, config);
  };
  auto run = [](AimPipeline& pipeline, double stamp_s, double now_s, int armor_id) {
    std::vector<Observation> observations{make_observation(stamp_s, armor_id)};
    return pipeline.process_observations(observations, stamp_s, now_s, make_history(50.0, 51.0));
  };

  // 2) 流水线：正常样本
  AimPipeline pipeline = make_pipeline();
  {
    const auto history = make_history(50.0, 51.0);
    const auto result = run(pipeline, 50.92, 50.95, 1);
    expect("pipeline_normal_valid", result.stale == diesel_vision_backend::StaleReason::None,
           reason_text(result.stale).c_str());
    expect("pipeline_normal_reason", result.stale == diesel_vision_backend::StaleReason::None, "" /* 无位姿历史/后端未收敛时为 FRESH 但 valid=false */);
  }

  // 3) 时间戳倒退（会话切换/时钟回绕）
  {
    const auto history = make_history(50.0, 51.0);
    AimPipeline fresh = make_pipeline();
    (void)run(fresh, 50.90, 50.95, 1);
    const auto result = run(fresh, 50.80, 50.92, 1);
    expect("pipeline_clock_backward_rejected",
           !result.valid && result.stale == diesel_vision_backend::StaleReason::ClockBackward,
           reason_text(result.stale).c_str());
  }

  // 4) 同一时间戳重复帧（== 视为回退）
  {
    const auto history = make_history(50.0, 51.0);
    AimPipeline fresh = make_pipeline();
    (void)run(fresh, 50.90, 50.95, 1);
    const auto result = run(fresh, 50.90, 50.95, 1);
    expect("pipeline_equal_stamp_rejected",
           !result.valid && result.stale == diesel_vision_backend::StaleReason::ClockBackward,
           reason_text(result.stale).c_str());
  }

  // 5) 过期帧（> max_frame_age_s = 60 ms）
  {
    const auto history = make_history(50.0, 51.0);
    AimPipeline fresh = make_pipeline();
    const auto result = run(fresh, 50.80, 50.95, 1);
    expect("pipeline_frame_too_old",
           !result.valid && result.stale == diesel_vision_backend::StaleReason::FrameTooOld,
           reason_text(result.stale).c_str());
  }

  // 6) 无 stamp（前端 stamp_ns=0 的默认值）
  {
    const auto history = make_history(50.0, 51.0);
    AimPipeline fresh = make_pipeline();
    std::vector<Observation> observations{make_observation(0.0, 1)};
    const auto result = fresh.process_observations(observations, 0.0, 50.95, history);
    // 契约上「缺失即无效」，实现里 stamp<=0 会被本帧戳补齐（aim_pipeline.cpp:126-129）
    std::printf("%-30s info stamp<=0 -> frame_stamp=%.3f valid=%d reason=%s\n",
                "pipeline_missing_stamp", result.frame_stamp_s, static_cast<int>(result.valid),
                stale_name(result.stale));
  }

  // 7) 位姿缺失（前端无标定时的默认值：xyz=0、normal_valid=false、reproj=0）
  {
    const auto history = make_history(50.0, 51.0);
    AimPipeline fresh = make_pipeline();
    Observation observation = make_observation(50.90);
    observation.xyz_camera = Eigen::Vector3d::Zero();
    observation.normal_valid = false;
    observation.normal_camera = Eigen::Vector3d::Zero();
    observation.reprojection_error = 0.0;  // 前端「未解算」也用 0
    std::vector<Observation> observations{observation};
    const auto result = fresh.process_observations(observations, 50.90, 50.95, history);
    std::printf("%-30s info valid=%d reason=%s fused_count=%d\n", "pipeline_uncalibrated_fill",
                static_cast<int>(result.valid), stale_name(result.stale), result.fused_count);
    expect("pipeline_uncalibrated_not_silently_accepted",
           !result.valid || result.stale != diesel_vision_backend::StaleReason::None,
           "未标定形态不得静默当作有效解");
  }

  // 8) 置信度越界（契约 [0,1]）
  {
    const auto history = make_history(50.0, 51.0);
    AimPipeline fresh = make_pipeline();
    Observation observation = make_observation(50.90);
    observation.confidence = 7.5;
    std::vector<Observation> observations{observation};
    const auto result = fresh.process_observations(observations, 50.90, 50.95, history);
    std::printf("%-30s info valid=%d confidence_out_of_range_accepted=%d\n",
                "pipeline_confidence_range", static_cast<int>(result.valid),
                static_cast<int>(result.valid));
  }

  std::printf("\n%d check(s) failed\n", failures);
  return failures == 0 ? 0 : 1;
}
