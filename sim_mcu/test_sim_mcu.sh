#!/usr/bin/env bash
# Build and live-test all applicable micro_ros_arduino_examples_platformio examples
# on Sim MCU against a real micro_ros_agent (UDP4).
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
AGENT_PORT=${SIM_MCU_AGENT_PORT:-8899}
export ROS_DOMAIN_ID=${ROS_DOMAIN_ID:-91}
export SIM_MCU_AGENT_IP=127.0.0.1
export SIM_MCU_AGENT_PORT="$AGENT_PORT"

EXAMPLES=(
  micro-ros_publisher
  micro-ros_subscriber
  micro-ros_subscriber_twist
  micro-ros_addtwoints_service
  micro-ros_time_sync
  micro-ros_types_handling
  micro-ros_reconnection_example
)

echo "=== [1/2] Building all 7 Sim MCU examples ==="
for ex in "${EXAMPLES[@]}"; do
  echo "--- Building $ex ---"
  (cd "$REPO_ROOT/$ex" && pio run -e sim_mcu)
done

echo "=== [2/2] Starting micro_ros_agent udp4 --port $AGENT_PORT (ROS_DOMAIN_ID=$ROS_DOMAIN_ID) ==="
if [ -n "${SIM_MCU_WS:-}" ] && [ -f "${SIM_MCU_WS}/install/local_setup.bash" ]; then
  set +u
  # shellcheck disable=SC1091
  source "${SIM_MCU_WS}/install/local_setup.bash"
  set -u
fi
export RMW_IMPLEMENTATION=rmw_fastrtps_cpp
AGENT_LOG=$(mktemp)
ros2 run micro_ros_agent micro_ros_agent udp4 --port "$AGENT_PORT" >"$AGENT_LOG" 2>&1 &
AGENT_PID=$!
cleanup() {
  kill "$AGENT_PID" 2>/dev/null || true
  wait "$AGENT_PID" 2>/dev/null || true
  rm -f "$AGENT_LOG"
}
trap cleanup EXIT
sleep 2
kill -0 "$AGENT_PID" 2>/dev/null || { echo "Agent failed to start:"; cat "$AGENT_LOG"; exit 1; }

run_with_check() {
  local ex=$1
  local desc=$2
  local check_cmd=$3
  echo "--- Live test: $ex ($desc) ---"
  local ex_log
  ex_log=$(mktemp)
  RMW_IMPLEMENTATION=rmw_microxrcedds "$REPO_ROOT/$ex/.pio/build/sim_mcu/program" >"$ex_log" 2>&1 &
  local ex_pid=$!
  local rc=0
  if ! timeout 15 bash -c "$check_cmd"; then
    rc=1
  fi
  kill "$ex_pid" 2>/dev/null || true
  wait "$ex_pid" 2>/dev/null || true
  if [ "$rc" -ne 0 ]; then
    echo "FAIL: $ex"
    echo "--- example log ---"
    cat "$ex_log"
    echo "--- agent log (tail) ---"
    tail -n 30 "$AGENT_LOG"
    rm -f "$ex_log"
    exit 1
  fi
  echo "PASS: $ex"
  rm -f "$ex_log"
}

run_with_check micro-ros_publisher "topic echo /micro_ros_arduino_node_publisher" \
  "ros2 topic echo --once /micro_ros_arduino_node_publisher std_msgs/msg/Int32 | grep -q 'data:'"

run_with_check micro-ros_subscriber "node + topic /micro_ros_arduino_subscriber" \
  "until ros2 topic list | grep -q '/micro_ros_arduino_subscriber'; do sleep 0.5; done; ros2 topic pub --once /micro_ros_arduino_subscriber std_msgs/msg/Int32 '{data: 1}'"

run_with_check micro-ros_subscriber_twist "node + topic /micro_ros_arduino_twist_subscriber" \
  "until ros2 topic list | grep -q '/micro_ros_arduino_twist_subscriber'; do sleep 0.5; done; ros2 topic pub --once /micro_ros_arduino_twist_subscriber geometry_msgs/msg/Twist '{linear: {x: 0.5}}'"

run_with_check micro-ros_addtwoints_service "service call /addtwoints (17 + 25 = 42)" \
  "until ros2 service list | grep -q '/addtwoints'; do sleep 0.5; done; ros2 service call /addtwoints example_interfaces/srv/AddTwoInts '{a: 17, b: 25}' | grep -q 'sum=42'"

run_with_check micro-ros_reconnection_example "topic echo /std_msgs_msg_Int32 (best_effort)" \
  "ros2 topic echo --qos-reliability best_effort --once /std_msgs_msg_Int32 std_msgs/msg/Int32 | grep -q 'data:'"

# micro-ros_time_sync prints synced time over Serial (stdout) and does not create a topic
echo "--- Live test: micro-ros_time_sync (epoch sync) ---"
TIME_LOG=$(mktemp)
RMW_IMPLEMENTATION=rmw_microxrcedds "$REPO_ROOT/micro-ros_time_sync/.pio/build/sim_mcu/program" >"$TIME_LOG" 2>&1 &
TIME_PID=$!
sleep 4
kill "$TIME_PID" 2>/dev/null || true
wait "$TIME_PID" 2>/dev/null || true
if grep -qE "20[2-9][0-9]|Time:|synced" "$TIME_LOG"; then
  echo "PASS: micro-ros_time_sync ($(head -n 2 "$TIME_LOG" | tr '\n' ' '))"
else
  echo "FAIL: micro-ros_time_sync (no time output)"
  cat "$TIME_LOG"
  rm -f "$TIME_LOG"
  exit 1
fi
rm -f "$TIME_LOG"

# micro-ros_types_handling publishes control_msgs/msg/JointJog (only if control_msgs is installed on ROS side)
if ros2 interface show control_msgs/msg/JointJog >/dev/null 2>&1; then
  run_with_check micro-ros_types_handling "topic echo /micro_ros_arduino_node_publisher (JointJog)" \
    "ros2 topic echo --once /micro_ros_arduino_node_publisher control_msgs/msg/JointJog | grep -q 'joint_names:'"
else
  echo "SKIP live echo for micro-ros_types_handling (control_msgs not installed in ROS host)"
fi

echo "=== ALL SIM MCU LIVE TESTS PASSED ==="
