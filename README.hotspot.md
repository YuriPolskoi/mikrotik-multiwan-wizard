# MikroTik Guest Hotspot & One-Time Voucher Add-on (RouterOS v7)

🌐 **Read in other languages:** [Українська (README.hotspot.uk.md)](README.hotspot.uk.md)  
⬅️ **Back to Main Wizard:** [Multi-WAN / Multi-LAN Failover Wizard (README.md)](README.md)

A standalone, non-destructive add-on module (**`wizard_hotspot_addon.rsc`**) for **MikroTik RouterOS v7.19+** that turns any selected LAN bridge (`bridge-LAN1..4`) into an isolated **Guest Captive Portal network with 8-digit numeric one-time vouchers** — without requiring the heavy `User Manager` package and without sacrificing **Gigabit FastTrack** throughput on your primary office LANs.

---

## ✨ Key Features

* **🚀 Preserves Full Gigabit FastTrack on Primary LANs:**
  Adds only the selected Guest bridge to a dedicated `HOTSPOT` interface list and updates your `FastTrack` rule with `in-interface-list=!HOTSPOT out-interface-list=!HOTSPOT`. Office LANs retain 100% software/hardware FastTrack acceleration while the Guest bridge enforces Captive Portal redirection, session timers, and per-client rate limits.

* **🔢 Frictionless 8-Digit Single-Field Login (`1 Code = 1 Device`):**
  * Custom lightweight `login.html` presents **a single "Access Code" input field** that automatically triggers the numeric keypad on iOS and Android smartphones (`inputmode="numeric"`). Any spaces or hyphens (e.g., `4829 1753`) are stripped automatically on submit.
  * **Android Private DNS (DoT) Friendly:** Redirects directly via the guest bridge gateway IP (`http://<gateway_ip>/login`) without fake local domain names, ensuring instant Captive Portal pop-ups on modern devices.
  * **Automatic MAC Locking:** Upon first login, the `on-login` hook binds the guest device's MAC address to the voucher (`shared-users=1`) and enables `mac-cookie`. The code cannot be shared with a second device, while the authorized device reconnects seamlessly after screen sleep for the remainder of the voucher's validity.

* **⏱️ True Wall-Clock Expiry from First Login + RTC-less Power-Loss Safety:**
  * Unlike native RouterOS `limit-uptime` (which only counts active online time), vouchers expire based on **real wall-clock time** elapsed since first activation (e.g., `24h`, `4h`, or `7d` from first login).
  * **Safe on RTC-less Routers (RB750Gr3, hAP series, etc.):** If a guest logs in right after a power outage before NTP synchronizes the system clock, the voucher enters a `VCH|WAIT|...` state and automatically calculates its exact expiration timestamp (accounting for accrued `uptime`) as soon as NTP syncs.

* **🖨️ Printable A4 HTML Voucher Cards & `.txt` List Stored in `flash/`:**
  * Automatically detects persistent `flash/` storage (essential on 16 MB SPI NOR boards like **RB750Gr3** where root `/file` is a RAM disk) so portal templates and voucher files survive reboots.
  * **Ready-to-Print `hotspot_vouchers.html`:** Renders a clean 3-column grid of voucher cards with dashed cut lines, high-legibility monospace digits (`4829 1753`), card numbering, portal title, validity info, and a built-in **Print** button (**24 cards** fit cleanly on **1 A4 sheet**).
  * Simultaneously generates a plain-text **`hotspot_vouchers.txt`** summary. Both files are stored outside the public Hotspot web folder so Wi-Fi guests cannot access them.

* **🛡️ L2/L3 Client-to-Client Isolation & Per-Guest Mbps Bandwidth Shaping:**
  * Configure symmetric or asymmetric **Download / Upload Mbps limits** per guest (or `0` for unlimited) both during initial setup and whenever generating new voucher batches.
  * Enforces L2 bridge port isolation (`horizon=1` + `/interface bridge filter`) alongside L3 `Firewall -> Forward` isolation (preventing ARP / Hotspot Universal Client hairpin bypasses).
  * When 2 or more LAN bridges exist on the router, management access (Winbox/SSH) and MAC-Winbox / Neighbor Discovery are automatically blocked from the Guest bridge *(left open only on single-LAN setups to prevent admin lockout)*.

---

## 📋 Requirements

1. A MikroTik router running **RouterOS v7.19+** (ideally configured first with [`wizard_multiwan_fasttrack.rsc`](README.md) with at least 2 LAN bridges — e.g., `bridge-LAN1` for trusted office/admin access and `bridge-LAN2` for guests).
2. RouterOS **`device-mode: advanced`** with `hotspot: yes` and `scheduler: yes` permissions enabled *(automatically checked on startup with guided activation if restricted)*.

---

## 🚀 Installation & Initial Setup

### Step 1. Upload & Import the Add-on

1. Drag and drop **`wizard_hotspot_addon.rsc`** into **Winbox -> Files**.
2. Open **New Terminal** and import the module:
   ```routeros
   /import file-name=wizard_hotspot_addon.rsc
   ```
   This installs 4 scripts into **System -> Scripts**:
   * `hotspot-setup` — interactive wizard to deploy Hotspot on a chosen LAN bridge;
   * `hotspot-gen-vouchers` — standalone batch generator & speed-limit updater;
   * `hotspot_voucher_cleanup` — background lifecycle manager (triggered every minute by scheduler);
   * `hotspot-remove` — clean uninstaller that restores full FastTrack on the bridge.

### Step 2. Run `hotspot-setup`

In **New Terminal**, run:

```routeros
/system/script/run hotspot-setup
```

> **ℹ️ If your router is in `device-mode: home` or `basic`:**
> The wizard will detect restricted `hotspot` or `scheduler` permissions and offer to initiate the switch to `advanced` mode (`yes`). Within 10 minutes, physically confirm by briefly pressing the **MODE / RESET** button on the router or unplugging and reconnecting the power cable *(do NOT use software `/system reboot`, as it cancels `device-mode` changes!)*. Once rebooted, run `/system/script/run hotspot-setup` again.

The wizard guides you through (press **`Ctrl + C`** anytime to abort without changes):

1. **Select Guest LAN Bridge** from detected `bridge-LAN1..4` interfaces.
2. **Portal Title** shown on the guest login page and printed voucher cards (default: `Guest Wi-Fi`).
3. **Per-Guest Speed Limit in Mbps:** Download and Upload rate limits (e.g., `10` Mbps, or `0` for unlimited).
4. **Initial Voucher Batch:** Validity duration from first login (`24h`, `4h`, `7d`, `30m`, etc.) and voucher count (default: **`24`** — 1 A4 page).
5. **Review `HOTSPOT CONFIGURATION SUMMARY`:** Type **`yes`** to deploy, **`retry`** to re-enter answers, or **`no`** to exit untouched.

### Step 3. Download & Print Voucher Cards

1. Open **Winbox -> Files**.
2. Drag **`flash/hotspot_vouchers.html`** (or `hotspot_vouchers.html` on boards without a `flash` folder) to your computer and open it in any web browser.
3. Click the **Print** button (in your browser's print dialog, uncheck *Headers and footers* and keep scale at *100%* for best fit).

> 💡 **A4 Page Sizing Guide:** 1 A4 page = **24** vouchers; 2 A4 pages ≈ **48–51** vouchers; 4 A4 pages ≈ **96–105** vouchers.

---

## 🔄 Generating New Vouchers & Updating Speed Limits

Whenever you need a fresh batch of codes or want to adjust guest bandwidth limits on a live router, run:

```routeros
/system/script/run hotspot-gen-vouchers
```

The generator displays current database counts (`Unused (NEW)`, `Active`, `Expired`) and lets you:

* choose how to handle existing vouchers:
  * **`keep`** *(default on Enter)* — keep all existing codes and append the new batch;
  * **`expired`** — purge `EXPIRED` codes immediately while keeping unused and active ones;
  * **`replace`** — remove all old unused (`NEW`) and `EXPIRED` codes before generating the new batch *(currently active guests stay connected without interruption)*;
* keep the current speed limit (**`Enter`**), set a new Mbps limit (**`1..1000`**), or remove speed limits (**`0`**);
* set the validity duration and count for the new batch, refreshing `hotspot_vouchers.html` and `hotspot_vouchers.txt`.

---

## 🔍 Voucher Lifecycle in `IP -> Hotspot -> Users`

You can audit every voucher at a glance in Winbox under **IP -> Hotspot -> Users** via its `Comment` tag:

| `Comment` Tag | Account State | Meaning |
| :--- | :--- | :--- |
| `VCH\|NEW\|24h\|batch=...` | Enabled | **Dormant voucher.** Never used yet; remains valid indefinitely until first guest login. |
| `VCH\|ACT\|<exp>\|dur=24h\|...` | Enabled + `MAC` bound | **Active voucher.** Bound to the guest device's MAC address; counting down real wall-clock time until `<exp>`. |
| `VCH\|WAIT\|24h\|...` | Enabled + `MAC` bound | **Waiting for NTP sync.** Activated right after power-on before system clock sync; automatically converts to `VCH\|ACT\|...` once NTP locks. |
| `VCH\|EXPIRED\|<del>\|exp=...` | Disabled (`disabled=yes`) | **Expired (24h audit hold).** Active session and cookies were terminated. Kept disabled for **24 hours** so staff can verify expired codes in Winbox before automatic deletion. |

> 💡 **External Wi-Fi Access Points Tip:** RouterOS enforces isolation across separate bridge ports and L3 routing. If multiple Wi-Fi guests connect through the same external Wi-Fi Access Point plugged into a single MikroTik port, make sure **Client Isolation / Guest Mode** is also enabled on the Wi-Fi Access Point itself to block direct radio-level peer traffic.

> ℹ️ **Windows PC Note:** After entering a voucher on Windows, Microsoft's NCSI connectivity check (`msftconnecttest.com/redirect`) may automatically open `msn.com` in the default browser — this is standard Windows behavior. On iOS and Android devices, the system Captive Portal sheet simply closes automatically.

---

## 🧹 Uninstalling Hotspot from a Bridge

To completely remove Hotspot from a bridge, clean up all `hotspot*` files from `flash/`, remove isolation rules, and restore full FastTrack acceleration on that LAN:

```routeros
/system/script/run hotspot-remove
```

---

## 🤝 Support & Feedback

* **Author:** Yurii Polskoi (co-engineered with Gemini)
* **Signal:** `yurapolskoy.01`
* **Project Repository:** [mikrotik-multiwan-wizard](https://github.com/YuriPolskoi/mikrotik-multiwan-wizard/)

**Glory to Ukraine! 🇺🇦**
