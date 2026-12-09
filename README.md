# micro_ros_arduino_examples_platformio

[![CI](https://github.com/hippo5329/micro_ros_arduino_examples_platformio/actions/workflows/ci.yml/badge.svg)](https://github.com/hippo5329/micro_ros_arduino_examples_platformio/actions/workflows/ci.yml)

Port of examples from [micro_ros_arduino](https://github.com/micro-ROS/micro_ros_arduino) to PlatformIO, using [`hippo5329/micro_ros_platformio`](https://github.com/hippo5329/micro_ros_platformio) (ROS 2 Humble, Jazzy, Kilted, Lyrical, Rolling, ESP32 Arduino core 3.x, and Linux Sim MCU).

For full setup and usage instructions, see the [Wiki](https://github.com/hippo5329/micro_ros_arduino_examples_platformio/wiki).

## Supported examples

| Example | Sim MCU (`[env:sim_mcu]`) | Bare-metal MCUs | ESP32 (FreeRTOS) | Notes |
| --- | :---: | :---: | :---: | --- |
| `micro-ros_publisher` | Yes (live CI) | Yes | Yes | Publishes `std_msgs/Int32` on `/micro_ros_arduino_node_publisher` |
| `micro-ros_subscriber` | Yes (live CI) | Yes | Yes | Subscribes to `/micro_ros_arduino_subscriber` |
| `micro-ros_subscriber_twist` | Yes (live CI) | Yes | Yes | Subscribes to `/micro_ros_arduino_twist_subscriber` (`geometry_msgs/Twist`) |
| `micro-ros_addtwoints_service` | Yes (live CI) | RAM-dependent* | Yes | Service `/addtwoints` (`example_interfaces/srv/AddTwoInts`); requires `RMW_UXRCE_MAX_SERVICES >= 1` |
| `micro-ros_time_sync` | Yes (live CI) | Yes | Yes | Synchronizes epoch time with `micro_ros_agent` |
| `micro-ros_types_handling` | Yes (live CI) | RAM-dependent* | Yes | Dynamic & static memory allocation with `micro_ros_utilities` |
| `micro-ros_reconnection_example` | Yes (live CI) | Yes | Yes | Agent ping + automatic session reconnection |

*\* Not all MCUs support every feature due to RAM and RTOS/kernel limits. Very-low-memory boards (`due`, `zero`, `nanorp2040connect`, `teensy3x`) use reduced RMW entity pools and may not fit services or large dynamic messages. See the [MCU capability notes in the Wiki](https://github.com/hippo5329/micro_ros_arduino_examples_platformio/wiki#mcu-memory-and-kernel-limits).*

### Unsupported examples (board/sensor specific)

- `micro-ros_IMU_ML`
- `micro-ros_tf_publisher`
- `micro-ros_decibels`

### Removed duplicates

- `micro-ros_publisher_ethernet` (covered by `micro-ros_publisher` with `teensy41_eth` / `esp32_eth`)
- `micro-ros_publisher_wifi` (covered by `micro-ros_publisher` with `esp32_wifi` / `portenta_h7_m7_wifi`)

## Quick start: Sim MCU (no hardware required)

Every supported example can be built and run natively on Linux using PlatformIO `platform = native` (via [`hippo5329/micro_ros_platformio`](https://github.com/hippo5329/micro_ros_platformio)), speaking UDP4 to a real `micro_ros_agent`:

```bash
# 1. Build the native host micro-ROS client workspace once (in a ROS 2 Jazzy environment)
./sim_mcu/build_client_ws.sh /tmp/sim_mcu_ws jazzy

# 2. Build and run an example
cd micro-ros_publisher
SIM_MCU_WS=/tmp/sim_mcu_ws ROS_DISTRO=jazzy pio run -e sim_mcu

# Terminal 1: start micro-ROS agent
ros2 run micro_ros_agent micro_ros_agent udp4 --port 8888

# Terminal 2: run the simulated MCU
./.pio/build/sim_mcu/program

# Or run the full automated build + live test suite:
SIM_MCU_WS=/tmp/sim_mcu_ws ./sim_mcu/test_sim_mcu.sh
```
