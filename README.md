# MikroTik RouterOS v7 Multi-WAN / Multi-LAN Failover Wizard

[![RouterOS](https://img.shields.io/badge/RouterOS-v7.19%2B-blue.svg)](https://mikrotik.com/download)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

[🇺🇦 Українська версія документації](README.uk.md)

An interactive CLI configuration wizard for MikroTik RouterOS v7. It automates the deployment of a **Multi-WAN (2–4 ISPs)** and **Multi-LAN (1–4 isolated subnets)** architecture with Policy-Based Routing (PBR), Netwatch ICMP failover, and automatic connection tracking cleanup.

---

## ✨ Key Features

* **Multi-WAN Support (2 to 4 ISPs):** Supports `DHCP`, `Static IP`, and `PPPoE` connections, including optional `802.1Q VLAN` tagging on physical interfaces (supports shared physical ports with mixed untagged/tagged WANs).
* **Multi-LAN Isolation (1 to 4 subnets):** Creates separate bridges (`bridge-LAN1`..`4`), DHCP servers, and dedicated routing tables (`rtab-LAN1`..`4`). Inter-VLAN/Inter-LAN traffic is blocked by default at the firewall level.
* **Per-LAN Failover Priorities:** Define custom ISP priority order independently for each LAN subnet (e.g., LAN1 uses ISP1 -> ISP2, while LAN2 uses ISP2 -> ISP1).
* **Smart Netwatch & Connection Flushing:** Uses dedicated routing rules (`/routing rule`) to force ICMP health checks (`9.9.9.9`, `1.1.1.1`, `8.8.4.4`, `208.67.222.222`) strictly through their respective ISP gateways. Automatically flushes stale connections (`clear_conn`) on failover or failback.
* **Dynamic DHCP Gateway Sync:** Automatically updates static/check routes if a DHCP ISP changes its dynamic gateway.
* **Baseline Hardening:** Disables insecure services (`telnet`, `ftp`, `www`, `api`, `api-ssl`), configures stateful firewall rules, and sets NTP time synchronization (`Europe/Kyiv`).

---

## 📋 Prerequisites

1. **Firmware:** MikroTik RouterOS **v7.19 or higher**.
2. **Clean State (Recommended):** Reset the router with no default configuration before running the wizard.

---

## 🚀 Quick Start / Installation

1. **Reset the router configuration** (via WinBox or Terminal):
   * **WinBox:** `System` -> `Reset Configuration` -> check **No Default Configuration** -> click `Reset Configuration`.
   * **Terminal:**
     ```routeros
     /system/reset-configuration no-defaults=yes
     ```
2. **Upload** `wizard_multiwan.rsc` to the router's root directory (drag & drop into WinBox `Files`).
3. **Open a New Terminal** in WinBox and import the script:
   ```routeros
   /import file-name=wizard_multiwan.rsc
   ```
4. **Run the interactive wizard:**
   ```routeros
   /system/script/run script-setup
   ```
5. **Follow the on-screen prompts** to enter your WAN interfaces, connection types, LAN subnets, and ISP failover priorities.
6. **Assign LAN ports:** Once the script finishes, go to `Bridge` -> `Ports` and add your physical Ethernet/SFP interfaces to the generated bridges (`bridge-LAN1`, `bridge-LAN2`, etc.).

---

## ⚠️ Important Notes

* **Destructive Action:** Running `script-setup` wipes existing IP addresses, bridges, routes, firewall rules, DHCP settings, and resets physical interface names to defaults (`ether1`, `sfp1`, etc.) before applying the new configuration.
* **DNS & NTP:** The wizard configures `8.8.8.8` and `1.1.1.1` as upstream DNS servers and sets the timezone to `Europe/Kyiv`. Adjust these after deployment if needed.

---

## 💬 Feedback & Support

If you have questions, suggestions, or encounter any issues, feel free to reach out on **Signal**: `yurapolskoy.01`

**Authors:** Yurii Polskoi & Gemini  
🇺🇦 *Glory to Ukraine!*
