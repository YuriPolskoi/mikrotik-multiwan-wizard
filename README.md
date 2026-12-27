# MikroTik Multi-WAN / Multi-LAN Failover Wizard (RouterOS v7)

🌐 **Read in other languages:** [Українська (README.uk.md)](README.uk.md)  
🎟️ **Optional Guest Network Module:** [Guest Hotspot & Voucher Generator Add-on (README.hotspot.md)](README.hotspot.md)

An interactive CLI configuration wizard for **MikroTik RouterOS v7.19+** that sets up a complete, production-ready **Multi-WAN (2–4 ISPs)** and **Multi-LAN (1–4 isolated networks)** environment engineered for **200–500+ concurrent clients** with automatic failover, **Fail-Open / Last-Resort protection**, **full FastTrack / Gigabit throughput**, pfSense-style packet loss monitoring, live RAM dashboard & RAM Graphing, zero-log-spam LED & melodic beeper alerts, and zero-window security hardening — in just a couple of minutes.

## ✨ Key Features

* **🚀 Full Gigabit Speed (FastTrack + Routing Rules):**
  Uses RouterOS v7 Policy Routing (`/routing rule` / RPDB) instead of heavy Firewall Mangle rules. Compatible with software FastTrack and L3HW Offloading — even entry-level routers like **RB750Gr3 (hEX)** achieve **850–940 Mbps** instead of hitting a \~350 Mbps CPU bottleneck.

* **🌐 Flexible Multi-WAN (2 to 4 ISPs):**
  * Supports **DHCP**, **Static IP**, and **PPPoE** connections (with safe DHCP lease handling that preserves valid gateway routes during link flaps).
  * Supports **VLAN tagging** on WAN interfaces (including shared/hybrid physical ports carrying WAN VLANs + untagged LAN traffic).
  * Custom ISP naming (e.g., `ISP1-Maxnet`, `ISP2-Starlink`) propagated across interfaces, DHCP clients, routes, routing rules, Netwatch, and logs.

* **🛟 Smart Fail-Open / Last-Resort Route Protection:**
  * Prevents total connectivity blackouts when only one degraded ISP remains (e.g., **Starlink** experiencing temporary 35% packet loss while primary fiber ISPs are down).
  * **3-Tier Central Route Sync:**
    1. *Healthy ISPs available:* Only healthy (`up`) routes stay enabled; degraded/dead routes are disabled.
    2. *All ISPs exceed loss threshold, but at least one still passes traffic (`loss < 100%`):* Keeps the surviving degraded ISP active (`LAST-RESORT` status) without dropping active user sessions, while keeping `100%`-loss links disabled.
    3. *Total blackout (`100%` loss on all WANs):* Keeps all routes enabled in standard priority order for instant zero-delay recovery the millisecond any link comes back online.

* **🏢 Multi-LAN with Custom ISP Priorities (1 to 4 LANs):**
  * Each LAN gets its own bridge, DHCP server, and dedicated failover priority table (e.g., `LAN1` uses `ISP1 -> ISP2`, while `LAN2` uses `ISP2 -> ISP1`).
  * Bitwise IPv4 validation for `/24`, `/23`, and `/22` subnets (up to 1022 hosts per LAN) with automatic full-range DHCP pool calculation and subnet overlap protection.
  * Strict inter-LAN isolation out of the box, while keeping an easy 1-rule path in `Firewall -> Filter` to allow shared printers or NAS devices across subnets.

* **⚡ High-Density Tuning for 200–500+ Clients:**
  * **RAM-Adaptive DNS Engine:** Raised concurrency limits (`1000` UDP queries / `200` TCP sessions to prevent `SYN flooding on tcp port 53` warnings during WAN failovers), auto-sized DNS cache (`8–32 MiB` based on router RAM), faster upstream failover (`1s` / `5s`), and non-overlapping Anycast DNS resolvers (`8.8.8.8`, `1.0.0.1`, `208.67.220.220`) completely decoupled from Netwatch probe routes.
  * **Conntrack, ARP & DHCP Optimization:** RFC 5382 NAT timeouts (`tcp-established=2h`, `udp=20s/2m`) prevent dead session exhaustion, enlarged neighbor table (`4096–16384` entries with `5m` ARP timeout) cuts broadcast noise in `/22` Wi-Fi segments, and `4h` authoritative DHCP leases balance low broadcast overhead with rapid guest IP recycling.

* **🧭 Safe Interactive Prompts, `device-mode` Guard, `Configuration Summary` & Winbox Session Protection:**
  * **Automatic `device-mode` & Firmware Version Check:** Accurately parses both stable releases and testing suffixes (`rc`, `beta`, `alpha`). If a factory-shipped router is locked in `home` or `basic` `device-mode` (where `scheduler` or `hotspot` is restricted), the wizard detects this upfront and guides you through switching to `advanced` mode before asking any questions.
  * **Non-Destructive Data Collection:** Your router's existing configuration remains untouched while answering questions (ports are matched by factory `default-name`, and all temporary inputs live strictly in `:local` RAM variables). Pressing **`Ctrl + C`** at any prompt aborts cleanly without leaving sensitive data in `Environment`.
  * **Full `Configuration Summary` & `retry` Loop:** Before touching a single setting, the wizard prints a structured review table (including unmasked admin and PPPoE passwords so you can verify every character before lock-in) with three choices: **`yes`** (apply), **`retry`** (restart prompts immediately), or **`no`** (exit untouched).
  * **Detached `[Enter]` Finalization:** The completion report is displayed while your terminal is still connected. Once you press **`[Enter]`**, a detached background job (`:execute`) atomically attaches `ether1..ether24` to `bridge-LANx` and finalizes user lockdown — guaranteeing 100% completion even if your MAC-Winbox session disconnects on the first bridged port.

* **📊 pfSense-Style ISP Monitoring (`dpinger` logic), Live RAM Dashboard & RAM Graphing:**
  * Continuous ICMP probing (`20 packets` every `10s` at `450ms` intervals + `1s` timeout = `9.55s` train fitting cleanly inside each `10s` window with **5% loss resolution**).
  * Triggers failover on real link degradation (`>= 30%` packet loss or `> 500ms` average RTT), tuned to avoid false positives on **Starlink** and **4G/LTE** modems.
  * **Zero Flash Wear RAM Dashboard:** Driven by `System -> Scheduler` (`isp_status_dashboard`) and `isp_status_update`, live ISP status (`ONLINE`, `DEGRADED`, `LAST-RESORT`, `DOWN`), packet loss %, RTT, Jitter, and degradation counters update every 10 seconds in `System -> Scripts -> Environment` (stored purely in RAM).
  * **Optional RAM-Only `Tools -> Graphing`:** Optionally enables historical utilization graphs for CPU, RAM, all WAN interfaces, and LAN bridges with `store-on-disk=no` (zero NAND/NOR flash wear) restricted to the `LAN1` subnet.

* **🔄 Surgical Connection Tracking Cleanup (`clear_conn` with Anti-Storm Lock):**
  * When an ISP fails or recovers and a LAN's active gateway actually changes, only stale NAT/UDP sessions (VoIP/SIP, WireGuard, video calls) belonging to that specific LAN subnet are flushed — unaffected LANs experience zero disruption.

* **💡 Hardware `user-led` (`/blink`) & 🔊 Melodic Beeper Alerts:**
  * **Zero-Spam LED Codes:** Automatically detects `user-led`; stays solid ON when all ISPs are healthy and uses the hardware runtime `/blink` command to blink `1..4` times for downed ISPs — **zero `system,info` log spam and zero flash writes**.
  * **Audible WAN Down/Up Alerts (on boards with a piezo beeper):** Optional melodic triad + WAN-number tone alerts (`isp_beep_monitor`). Always created in `System -> Scheduler` (enabled or pre-disabled based on your wizard answer) so you can mute or unmute alerts anytime with a single click in Winbox.

* **🛡️ Pre-WAN Zero-Window Security Hardening:**
  * Disables insecure services (`telnet`, `ftp`, `www`, `api`, `api-ssl`), enforces strong admin password validation (8+ chars, upper/lower case, digit, special character), optionally replaces the default `admin` user, and activates `Firewall -> Input` protection **before** any WAN IP/DHCP/PPPoE interface goes live.

---

## 🎟️ Optional Add-on: Guest Hotspot & One-Time Voucher System

Need to turn one of your LAN bridges (for example, `bridge-LAN2`) into an isolated **Guest Wi-Fi / Captive Portal network with printable 8-digit one-time vouchers**? Use the standalone, non-destructive **`wizard_hotspot_addon.rsc`** module included in this repository:

* **Preserves Gigabit FastTrack on Office LANs:** Surgically excludes only the selected Guest bridge from FastTrack while keeping full hardware/software FastTrack speed for all primary LANs.
* **True Wall-Clock Expiry from First Login (`1 Code = 1 Device`):** Vouchers stay dormant until first use, automatically bind to the guest device's MAC address, handle RTC-less power outages safely (NTP sync wait state), and enforce automatic session kick + 24-hour `EXPIRED` audit retention before cleanup.
* **Printable A4 HTML Voucher Cards & `.txt` Export in `flash/`:** Generates ready-to-print `hotspot_vouchers.html` sheets (24 large, easy-to-read monospace cards per A4 page with dashed cut lines), configurable per-guest Mbps speed limits, and L2/L3 client-to-client isolation.

👉 **[Full Guest Hotspot Add-on Guide & Documentation (README.hotspot.md)](README.hotspot.md)**

---

## 📋 Requirements

1. **MikroTik Router** running **RouterOS v7.19 or newer** (Long-Term or Stable channel recommended; `rc` / `beta` testing builds are also supported).
2. **RouterOS `device-mode: advanced`** (required for `scheduler` and optional `hotspot` features — verified automatically on wizard startup).
3. **Winbox** (v3 or v4) for uploading the script and running the interactive terminal wizard.
4. Recommended to run on a clean router (`No Default Configuration`), though the script includes an automated cleanup phase (executed only after your final confirmation).

## 🚀 Quick Start Guide

> **⚠️ WARNING:** Confirming configuration deployment at the end of the wizard will **erase all existing network configurations** on the router! Back up your current settings before proceeding.

### Step 1. Reset the Router to Clean State

Reset your MikroTik without default configuration:

* **Via Winbox:** `System` -> `Reset Configuration` -> check **`No Default Configuration`** -> click `Reset Configuration`.
* **Via Terminal:**
  ```routeros
  /system/reset-configuration no-defaults=yes
  ```

### Step 2. Upload the Wizard Script

1. Reconnect to the router via **Winbox** using its **MAC Address** (Neighbors tab).
2. Download `wizard_multiwan_fasttrack.rsc` from this repository.
3. Drag and drop the `.rsc` file into the Winbox **Files** window.

### Step 3. Import Modules & Run the Wizard

Open **New Terminal** in Winbox and run:

```routeros
/import file-name=wizard_multiwan_fasttrack.rsc
/system/script/run script-setup
```

*(Modular import installs the helper runtime scripts alongside `script-setup`, staying well within RouterOS's 64 KB single-script IPC limit.)*

> **ℹ️ Note on `device-mode: home` or `basic`:**
> Some factory-shipped MikroTik routers run in restricted `home` or `basic` `device-mode`, blocking `/system/scheduler`. If detected, the wizard will prompt you to initiate a switch to **`advanced`** mode (10-minute confirmation window):
> 1. Type `yes` when prompted in the terminal.
> 2. Within 10 minutes, **physically confirm** on the router by briefly pressing the **MODE** or **RESET** button, or **unplugging and reconnecting the power cable** *(do NOT run `/system reboot` in software — a software reboot cancels pending `device-mode` changes!)*.
> 3. Once the router boots back up, re-run `/system/script/run script-setup`.

### Step 4. Answer Prompts & Review `Configuration Summary`

> 💡 **Tip:** If you make a typo at any point during input, press **`Ctrl + C`** to abort immediately without altering your router, or wait for the summary screen and type **`retry`**.

The wizard validates every input and guides you through:

1. **Administrator Security:** Create a new `full`-group administrator (automatically removing `admin` upon completion) or set a strong password for `admin` (entered twice for confirmation).
2. **WAN Setup (2–4 ISPs):** Physical port (`ether1`, `sfp1`, etc.), optional VLAN ID (`2–4094`), connection type (`dhcp`, `static`, `pppoe`), and optional ISP name (e.g., `Maxnet`, `Starlink`).
3. **LAN Setup (1–4 LANs):** Subnet mask (`/24`, `/23`, or `/22`), gateway IP (validated as the first usable IP of the subnet), and WAN failover priority order (`Priority 1..N`).
4. **LAN Port Mapping (`ether1..ether24`):** Assign available Ethernet ports to your `bridge-LANx` interfaces (with a fast auto-assign option when configuring a single LAN).
5. **Optional Monitoring & Alerts:** Choose whether to enable RAM-only `Tools -> Graphing` and audible beeper alerts for WAN Down/Up transitions.
6. **Review `CONFIGURATION SUMMARY`:** Double-check all settings (including visible passwords):
   * type **`yes`** — wipe old settings and apply the new configuration;
   * type **`retry`** — discard answers and restart the prompts from the beginning;
   * type **`no`** — exit safely without changing anything.
7. **Final `[Enter]` Confirmation:** Read the completion instructions in the terminal and press **`Enter`**. A detached background task will attach your Ethernet ports to the LAN bridges and finalize security — then simply reconnect via Winbox using your new credentials.

## 📊 Monitoring Your ISPs & Resources in Winbox

### 1. Live RAM Dashboard (`System -> Scripts -> Environment`)

Open **System -> Scripts -> Environment** in Winbox. The scheduler task `isp_status_dashboard` runs `isp_status_update` every 10 seconds, polling live Netwatch probe metrics into RAM variables (zero flash memory wear) and acting as a route state watchdog:

```text
WAN1_Status = [ISP1-Maxnet] DOWN | Loss: 100% (20/20) | RTT: timeout | Jitter: - | LossEvents: 12 (Max: 100%)
WAN2_Status = [ISP2-Starlink] LAST-RESORT | Loss: 35% (7/20) | RTT: 62.4ms | Jitter: 24.1ms | LossEvents: 5 (Max: 40%)
WAN3_Status = [ISP3-Backup] DOWN | Loss: 100% (20/20) | RTT: timeout | Jitter: - | LossEvents: 8 (Max: 100%)
```

*Status indicators:*

* **`ONLINE`** — Link is healthy (`0%` packet loss).
* **`DEGRADED`** — Minor packet loss detected (`5%–25%`), link is still within acceptable thresholds (`< 30%`).
* **`LAST-RESORT`** — Link exceeded the `30%` loss or `500ms` RTT threshold, but is kept active via **Fail-Open** logic because no healthier ISP is currently available.
* **`DOWN`** — Link has failed and traffic has been rerouted to a healthier ISP.

*Degradation events (`>= 10%` loss), recovery to `0%`, Fail-Open activations, and LAN gateway switches are automatically recorded in **System -> Log**.*

### 2. Native Netwatch Metrics (`Tools -> Netwatch`)

Open **Tools -> Netwatch**, click the column selector arrow in the top-right corner -> **Show Columns**, and enable:

* `Loss %`
* `RTT Avg`
* `RTT Jitter`

### 3. Resource & Interface Graphs (`Tools -> Graphing`)

If enabled during setup, open **Tools -> Graphing** (`Resource Graphs` and `Interface Graphs` tabs) in Winbox to inspect daily, weekly, and monthly CPU, RAM, WAN, and LAN bridge utilization charts. All RRD data is kept strictly in RAM (`store-on-disk=no`), ensuring zero flash wear.

### 4. Hardware LED Blink Codes (`user-led` via `/blink`)

If your MikroTik model has a programmable `user-led` (`USR/ACT` indicator):

* **Solid ON:** All ISPs are online.
* **1..4 blinks:** Corresponding `WAN1..WAN4` is down.
  *(Uses the hardware runtime `/blink` command so periodic blinking produces **zero log entries** and **zero flash writes**. If multiple ISPs are down simultaneously, the LED plays their blink sequences one after another with a short pause in between.)*

### 5. Audible Beeper Alerts (`isp_beep_monitor`)

On MikroTik models equipped with a built-in piezo speaker (e.g., RB750Gr3, RB2011/3011/4011, hAP ac², CCR10xx):

* **WAN Down Alert:** Plays a descending 3-note triad (`1320 -> 1046 -> 784 Hz`), pauses `700ms`, then sounds `1..4` low-pitched tones (`660 Hz`) matching the WAN number.
* **WAN Recovery Alert:** Plays an ascending 3-note triad (`784 -> 1046 -> 1320 Hz`), pauses `700ms`, then sounds `1..4` high-pitched tones (`1568 Hz`) matching the WAN number.
* **One-Click Mute / Unmute:** Open **System -> Scheduler**, select **`isp_beep_monitor`**, and click **Disable (`X`)** or **Enable (`✓`)** anytime. *(Startup states are learned silently on boot without false alarms, and simultaneous multi-WAN events are queued sequentially.)*

## ⚡ High-Density Network Tuning (200–500+ Clients)

Default RouterOS settings are tailored for small home networks and quickly bottleneck under `/23` or `/22` office/campus loads. The wizard automatically applies enterprise-grade parameters scaled to your router's available RAM:

| Subsystem | RouterOS Default | Wizard Setting | Purpose |
| :--- | :--- | :--- | :--- |
| **DNS Concurrent Queries** | `100` | **`1000`** | Prevents DNS drops during simultaneous client reconnects or WAN failovers. |
| **DNS TCP Sessions** | `20` | **`200`** | Eliminates `possible SYN flooding on tcp port 53` kernel backlog overflows when clients fall back to TCP DNS. |
| **DNS Cache Size** | `2048KiB` | **`8192KiB` – `32768KiB`** *(auto by RAM)* | `16 MiB` on 256 MB RAM models (e.g., RB750Gr3) and `32 MiB` on 512+ MB models (RB5009/CCR) with `cache-max-ttl=1d`. |
| **DNS Timeouts & Upstreams** | `2s` / `10s` | **`1s` / `5s`** (`8.8.8.8`, `1.0.0.1`, `208.67.220.220`) | Fast resolver failover using 3 independent Anycast IPs that never collide with pinned Netwatch probe hosts. |
| **Conntrack Timeouts** | `tcp-established=1d`, `udp=30s/3m` | **`tcp-established=2h`**, **`udp=20s/2m`** | RFC 5382 compliant; reclaims stale mobile/laptop NAT sessions 12x faster, keeping RAM free and `clear_conn` instant. |
| **ARP / Neighbor Table** | `arp-timeout=30s` | **`arp-timeout=5m`**, `max-entries=4096..16384` | Cuts ARP broadcast traffic 10x across large `/22` bridged and Wi-Fi networks while preventing neighbor table overflow. |
| **DHCP Server** | `lease-time=10m` | **`lease-time=4h`**, `authoritative=yes` | Reduces DHCP renewal chatter 24x compared to clean-config defaults while recycling guest IPs several times a day. |

## 🔧 Post-Setup Tips & Common Tasks

### Allowing a Shared Printer or NAS Across Isolated LANs

By default, all LAN bridges are isolated from each other by the `Isolate LANs from each other` rule in `IP -> Firewall -> Filter`, while local destinations remain in the `main` routing table.
To grant all LANs access to a shared printer or NAS (e.g., `192.168.1.50`), add a single `accept` rule above the isolation rule:

```routeros
/ip firewall filter add chain=forward in-interface-list=LAN dst-address=192.168.1.50 \
    action=accept comment="Allow shared printer/NAS" \
    place-before=[find comment="Isolate LANs from each other"]
```

### Checking Active Gateway per LAN

Open **Routing -> Tables** in Winbox. The `Comment` field next to each `rtab-LANx` table dynamically displays the currently active gateway for that specific LAN.

### Probe Hosts Used by Netwatch

Each WAN monitors a dedicated high-availability public DNS IP via its own isolated routing table (`rtab-ISPx`):

* **WAN1:** `9.9.9.9` (Quad9)
* **WAN2:** `1.1.1.1` (Cloudflare Primary)
* **WAN3:** `8.8.4.4` (Google Secondary)
* **WAN4:** `208.67.222.222` (OpenDNS Primary)

*(Client devices receive the router's LAN IP as their DNS server via DHCP, while the router itself resolves DNS via non-overlapping Anycast servers `8.8.8.8`, `1.0.0.1`, and `208.67.220.220` so system DNS remains reachable regardless of which WAN is down.)*

## 🤝 Support & Feedback

* **Author:** Yurii Polskoi (co-engineered with Gemini)
* **Signal:** `yurapolskoy.01`
* **Issues & Pull Requests:** Feel free to open an issue or submit a PR in [this repository](https://github.com/YuriPolskoi/mikrotik-multiwan-wizard/).

**Glory to Ukraine! 🇺🇦**
