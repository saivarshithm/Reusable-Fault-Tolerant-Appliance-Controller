# P030: Reusable Fault-Tolerant Appliance Controller on FPGA

**Target Platform:** Digilent Basys 3 (`XC7A35T-1CPG236-1`)  
**Design Environment:** AMD Vivado 2026.1 | Verilog HDL  
**Clock:** 100 MHz Onboard Oscillator (Pin `W5`)  

---

## 1. Project Overview

Modern consumer appliances—such as industrial washing machines and water heaters—combine high-voltage heating elements, high-inertia spinning drums, and pressurized valves. When sensors fail or firmware hangs, the consequences can be dangerous.

[![Animated preview of the P030 appliance controller demo](docs/media/p030-controller-preview.gif)](https://raw.githubusercontent.com/saivarshithm/Reusable-Fault-Tolerant-Appliance-Controller/main/docs/media/p030-controller-demo.mp4)

[Watch the controller demo (MP4, 69.3 MiB)](docs/media/p030-controller-demo.mp4).

**P030** provides a modular, hardware-enforced safety framework in Verilog that demonstrates:
- **Multi-layer fault tolerance:** 2-of-3 majority sensor voter with settling qualification.
- **Supervisory Watchdog Timers:** Hardware monitoring of critical progress signals (door lock feedback, heating pulses).
- **Instantaneous Combinational Safety Clamps:** Sub-10ns hardware cut-off of hazardous actuators (motor, heating element) upon fault detection.
- **Circular Audit Logger:** Persistent internal hardware memory tracking event codes and fault occurrences.
- **Dual-Appliance Demonstration:** Controls both a **Washing Machine** and a **Water Heater** on a single unified FPGA codebase.

---

## 2. Basys 3 Physical Mapping Reference

### Switches (`SW[7:0]`)
| Switch | Washing Machine Mode (`SW[7:6] = 00`) | Water Heater Mode (`SW[7:6] = 01`) |
| :--- | :--- | :--- |
| **SW7, SW6** | `00` (Selects Washing Machine) | `01` (Selects Water Heater) |
| **SW3, SW2, SW1** | Door Contact Sensors (Must be `111` for closed door) | Overtemperature Sensors (Normal = `000`; 2-of-3 trips fault) |
| **SW0** | Motor Thermal Interlock (`0` = Normal, `1` = Overheat) | Water Level Sensor (`1` = Water OK, `0` = Dry Run Protection) |

### Pushbuttons
* **BTNC (Center)**: System Reset (Active-low internal reset).
* **BTNL (Left)**: Start Command.
* **BTNR (Right)**: Hardware Progress / Door Lock Acknowledgment.
* **BTNU (Up)**: Manual Recovery from `SAFE_HOLD`.

### LEDs (`LD7` down to `LD0`)
| LED | Signal | Function in Washing Machine | Function in Water Heater |
| :--- | :--- | :--- | :--- |
| **LD7** | `heater_sel` | **OFF** (Washer mode active) | **ON** (Water Heater mode active) |
| **LD6** | `state_out[2]` | State bit 2 | State bit 2 |
| **LD5** | `state_out[1]` | State bit 1 | State bit 1 |
| **LD4** | `state_out[0]` | State bit 0 | State bit 0 |
| **LD3** | `fault_led` | Fault trip indicator | Fault trip indicator |
| **LD2** | `alarm_cmd` | Emergency Alarm indicator | Emergency Alarm indicator |
| **LD1** | `sec_cmd` | **Motor Command** | **Recirculation Pump Command** |
| **LD0** | `pri_cmd` | **Door Lock Command** | **Heater Element Command** |

### Four-Digit Seven-Segment Display
* **Digit 3 (Leftmost)**: Appliance Mode (`0` = Washing Machine, `1` = Water Heater).
* **Digit 2**: Active State (`0`=IDLE, `1`=LOCKING, `2`=LOCKED, `3`=RUNNING, `4`=COOLDOWN/UNLOCK, `5`=HEATING, `7`=SAFE_HOLD).
* **Digits 1 & 0 (Rightmost)**: 8-bit Accumulated Fault Counter (`fault_count[7:0]`).

---

## 3. Project File Hierarchy

```text
P030/
├── P030.xpr                         # Vivado Project File
├── run_p030_flow.tcl                # Automated Synthesis & Implementation Script
├── run_tb.tcl                       # Automated Behavioral Simulation Script
├── bitstream/p030_basys3_top.bit    # Basys 3 programming bitstream
├── docs/index.html                  # Project documentation and hardware demo guide
├── docs/media/p030-controller-demo.mp4  # Project demonstration video
├── P030.srcs/
│   ├── constrs_1/new/
│   │   └── p030_basys3.xdc          # Basys 3 Pin & Timing Constraints
│   ├── sim_1/imports/tb/
│   │   ├── tb_p030_basys3.v         # Integrated Self-Checking System Testbench
│   │   ├── tb_washing_machine.v     # Washing Machine Unit Testbench
│   │   └── tb_water_heater.v        # Water Heater Unit Testbench
│   └── sources_1/imports/rtl/
│       ├── cycle_timer.v            # 64-bit Parameterized Operational Timer
│       ├── debounce.v               # Button Debounce Filter
│       ├── event_logger.v           # Circular Evidence & Fault Logger
│       ├── input_sync.v             # Dual-Flip-Flop Clock Synchronizer
│       ├── p030_7seg_basys3.v       # 4-Digit Multiplexed Display Driver
│       ├── p030_assertions.v        # Formal / Simulation Safety Assertions
│       ├── p030_basys3_top.v        # Top-Level Basys 3 Board Wrapper
│       ├── p030_top.v               # Core Dual-Appliance Controller Integrator
│       ├── sensor_voter.v           # 2-of-3 Majority Voter with Settle Filter
│       ├── washing_machine_fsm.v    # Washing Machine Sequential FSM
│       ├── washing_machine_safe_outputs.v # Washing Machine Combinational Clamp
│       ├── washing_machine_top.v    # Washing Machine Appliance Top
│       ├── watchdog.v               # 64-bit Progress Watchdog Timer
│       ├── water_heater_fsm.v       # Water Heater Sequential FSM
│       ├── water_heater_safe_outputs.v    # Water Heater Combinational Clamp
│       └── water_heater_top.v       # Water Heater Appliance Top
```

---

## 4. Implementation & Timing Results

* **Device:** AMD Xilinx Artix-7 `XC7A35T-1CPG236-1`
* **Clock Frequency:** 100 MHz (Clock Period = 10.000 ns)
* **Worst Negative Slack (WNS):** `+4.599 ns` (Timing Met)
* **Total Negative Slack (TNS):** `0.000 ns`
* **Worst Hold Slack (WHS):** `+0.218 ns`
* **Design Rule Checks (DRC):** 0 Errors, 0 Warnings
* **Slice LUT Utilization:** 570 / 20,800 (2.74%)
* **Slice Register Utilization:** 471 / 41,600 (1.13%)
* **Simulation Sign-Off:** 23/23 Automated Assertions Passed (0 Errors)

## Support

<a href="https://www.buymeacoffee.com/saivarshithm"><img src="https://img.buymeacoffee.com/button-api/?text=Buy%20me%20a%20coffee&amp;emoji=&amp;slug=saivarshithm&amp;button_colour=5F7FFF&amp;font_colour=ffffff&amp;font_family=Cookie&amp;outline_colour=000000&amp;coffee_colour=FFDD00" alt="Buy saivarshithm a coffee" width="210"></a>
