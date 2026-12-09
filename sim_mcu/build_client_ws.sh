#!/usr/bin/env bash
# Build the host micro-ROS client workspace used by `[env:sim_mcu]`.
#
# Usage:
#   source /opt/ros/$ROS_DISTRO/setup.bash
#   ./sim_mcu/build_client_ws.sh [workspace_path] [distro]
#
# Defaults:
#   distro         = $ROS_DISTRO
#   workspace_path = ${SIM_MCU_WS:-$HOME/.micro_ros_sim_mcu_ws/$DISTRO}
set -euo pipefail

DISTRO=${2:-${ROS_DISTRO:?ROS_DISTRO not set (source /opt/ros/<distro>/setup.bash first)}}
WS=${1:-${SIM_MCU_WS:-$HOME/.micro_ros_sim_mcu_ws/$DISTRO}}
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

mkdir -p "$WS/src"
cd "$WS"

grep -vE '^\s*(#|$)' "$HERE/client.repos.txt" | while read -r dir url branch fallback; do
  [ -d "src/$dir/.git" ] && continue
  want=${branch//DISTRO/$DISTRO}
  if ! git ls-remote --exit-code --heads "$url" "$want" >/dev/null 2>&1; then
    [ -n "${fallback:-}" ] || { echo "ERROR: no branch $want in $url"; exit 1; }
    echo "[sim_mcu] $dir: no $want branch, falling back to $fallback"
    want=$fallback
  fi
  git clone -q --depth 1 -b "$want" "$url" "src/$dir"
done

# Skip example/lifecycle packages not needed for the host client libs
touch src/uros/rclc/rclc_examples/COLCON_IGNORE 2>/dev/null || true
touch src/uros/rclc/rclc_lifecycle/COLCON_IGNORE 2>/dev/null || true

cp "$HERE/host.meta" "$WS/src/colcon.meta"

ARGS=(--metas src --cmake-args -DBUILD_TESTING=OFF -DBUILD_SHARED_LIBS=ON -DCMAKE_BUILD_TYPE=Release)
colcon build --packages-up-to rosidl_typesupport_microxrcedds_c "${ARGS[@]}"
colcon build --packages-up-to rosidl_typesupport_microxrcedds_cpp "${ARGS[@]}"
set +u; . install/local_setup.bash; set -u
colcon build --packages-select builtin_interfaces unique_identifier_msgs service_msgs action_msgs "${ARGS[@]}"
set +u; . install/local_setup.bash; set -u
colcon build "${ARGS[@]}"

grep -q "^#define RMW_UXRCE_TRANSPORT_CUSTOM" install/rmw_microxrcedds/include/rmw_microxrcedds_c/config.h \
  || { echo "ERROR: rmw_microxrcedds was not built with RMW_UXRCE_TRANSPORT=custom"; exit 1; }

echo "[sim_mcu] Host client workspace ready: $WS (distro=$DISTRO)"
