# Multi-WAN/Multi-LAN Failover Wizard for RouterOS v7 (FastTrack + pfSense-Style Monitor + Fail-Open Edition)
# By Yurii Polskoi & Gemini

# 1. Check your router's firmware version; it must be 7.19 or higher.
# 2. Reset the MikroTik with no default configuration. Use Winbox: System -> Reset configuration -> No default configuration -> Reset configuration. Or use terminal: /system/reset-configuration no-defaults=yes
# 3. Upload this file to the MikroTik.
# 4. Open New Terminal in Winbox.
# 5. Input the command: /import file-name=wizard_multiwan_fasttrack.rsc
# 6. Run the script: /system/script/run script-setup
# 7. Follow the instructions.
# 8. View live ISP packet loss & RTT dashboard anytime in Winbox: System -> Scripts -> Environment (WAN1_Status..WAN4_Status) or Tools -> Netwatch.

#----------------------------------------------------------------

# 1. Перевірте версію прошивки роутера, вона має бути 7.19 або вище.
# 2. Видаліть із MikroTik усі налаштування через Winbox: System -> Reset configuration -> No default configuration -> Reset configuration, або через термінал: /system/reset-configuration no-defaults=yes
# 3. Завантажте цей файл на MikroTik.
# 4. Відкрийте термінал (New Terminal) в Winbox.
# 5. Введіть команду: /import file-name=wizard_multiwan_fasttrack.rsc
# 6. Запустіть скрипт командою: /system/script/run script-setup
# 7. Слідуйте інструкціям.
# 8. Живий дашборд втрат пакетів (%) та затримок (RTT/Jitter) доступний у Winbox: System -> Scripts -> Environment (змінні WAN1_Status..WAN4_Status) або Tools -> Netwatch.

# По всім питанням щодо роботи скрипта конфігурації звертайтеся в Signal: yurapolskoy.01
# !!!СЛАВА УКРАЇНІ!!!

:do { /system script remove [find name="script-setup"] } on-error={}
/system script add dont-require-permissions=no name=script-setup owner=admin policy=ftp,reboot,read,write,policy,test,password,sniff,sensitive,romon source="# --- Multi-WAN/Multi-LAN Failover Wizard for RouterOS v7 (FastTrack + pfSense-Style ISP Monitor + Fail-Open) ---\r\
    \n# Features:\r\
    \n# - Zero-Mangle RPDB Routing Rules + Universal FastTrack (v7.19+ / v7.21+ compatible)\r\
    \n# - Pre-WAN Security Hardening: Admin account/strong password & Input Firewall applied BEFORE WAN IPs go live\r\
    \n# - Custom ISP provider labels (e.g., ISP1-Kyivstar) across Interfaces, Routes, DHCP, Netwatch, Dashboard & LED\r\
    \n# - Native LAN subnet math (/24, /23, /22) with gateway & overlap validation\r\
    \n# - High-density tuning for 200-500+ clients: RAM-scaled DNS/ARP, 1000 DNS queries/200 TCP sessions, 2h TCP Conntrack\r\
    \n# - Interactive LAN Ethernet port assignment (ether1..ether24) with disconnect-safe finalization\r\
    \n# - Continuous pfSense-style ICMP loss/RTT monitoring (20x450ms in 10s window) + Scheduler-powered Live RAM Dashboard\r\
    \n# - Smart Fail-Open / Last-Resort Route Manager: never disables the last degraded WAN (<100% loss) or drops active sessions\r\
    \n# - Dynamic user-led ISP status monitor via runtime /blink (zero log spam & zero flash wear)\r\
    \n\r\
    \n\r\
    \n:global UserConfig [:toarray \"\"]\r\
    \n\r\
    \n:put \"\\n-----------------------------------------------------------------------------------------------\"\r\
    \n:put \"-------------------------------- Starting Configuration Wizard --------------------------------\"\r\
    \n:put \"-----------------------------------------------------------------------------------------------\"\r\
    \n\r\
    \n:put \"\\n*** Welcome to Multi-WAN/Multi-LAN Failover Wizard (FastTrack Edition) by Yurii Polskoi & Gemini ***\"\r\
    \n:put \"\\nIf this script doesn't work, please contact me on Signal: yurapolskoy.01\"\r\
    \n\r\
    \n# --- RouterOS Version Check ---\r\
    \n{\r\
    \n    :local osVer [/system resource get version]\r\
    \n    :local dot1 [:find \$osVer \".\"]\r\
    \n    :local dot2 [:find \$osVer \".\" (\$dot1 + 1)]\r\
    \n    :local space [:find \$osVer \" \" (\$dot1 + 1)]\r\
    \n    :local endOfMinor\r\
    \n    :if ([:len \$dot2] > 0) do={\r\
    \n        :set endOfMinor \$dot2\r\
    \n    } else={\r\
    \n        :if ([:len \$space] > 0) do={\r\
    \n            :set endOfMinor \$space\r\
    \n        } else={\r\
    \n            :set endOfMinor [:len \$osVer]\r\
    \n        }\r\
    \n    }\r\
    \n    :if ([:len \$dot2] > 0 && [:len \$space] > 0 && \$space < \$dot2) do={\r\
    \n        :set endOfMinor \$space\r\
    \n    }\r\
    \n    :local major [:tonum [:pick \$osVer 0 \$dot1]]\r\
    \n    :local minor [:tonum [:pick \$osVer (\$dot1 + 1) \$endOfMinor]]\r\
    \n    :if (\$major < 7 || (\$major = 7 && \$minor < 19)) do={\r\
    \n        :put \"Please update your router to the latest long term or stable RouterOS v7 firmware.\"\r\
    \n        :error \"!!!Update required!!! Current version \$osVer is below 7.19!\"\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n\r\
    \n:put \"\\nATTENTION!!! This script will clear all current settings! Continue (yes/no):\"\r\
    \n:if ([/terminal ask] != \"yes\") do={\r\
    \n    :error \"Exiting from script\"\r\
    \n}\r\
    \n\r\
    \n# --- CLEANUP ---\r\
    \n:put \"\\n[1/11] Cleaning up...\"\r\
    \n# Ensure MAC-Winbox remains accessible on all ports during cleanup & data collection\r\
    \n:do {/tool mac-server set allowed-interface-list=all} on-error={}\r\
    \n:do {/tool mac-server mac-winbox set allowed-interface-list=all} on-error={}\r\
    \n:do {/ip neighbor discovery-settings set discover-interface-list=all} on-error={}\r\
    \n\r\
    \n:do {/system scheduler remove [find name=\"isp_status_dashboard\"]} on-error={}\r\
    \n:do {/system scheduler remove [find name=\"isp_led_monitor\"]} on-error={}\r\
    \n:do {/system scheduler remove [find name=\"initial_routes\"]} on-error={}\r\
    \n:do {/system leds remove [find where leds~\"user-led\"]} on-error={}\r\
    \n:do {/tool netwatch remove [find]} on-error={}\r\
    \n:do {/system script remove [find name=\"isp_status_update\"]} on-error={}\r\
    \n:do {/system script remove [find name=\"clear_conn\"]} on-error={}\r\
    \n:do {/system script environment remove [find where (name~\"^WAN[1-4]_Status\\\$\" or name=\"IspStats\")]} on-error={}\r\
    \n:do {/ip address remove [find where !dynamic]} on-error={}\r\
    \n:do {/ip dhcp-client remove [find where !dynamic]} on-error={}\r\
    \n:do {/ip dhcp-server remove [find]} on-error={}\r\
    \n:do {/ip dhcp-server network remove [find]} on-error={}\r\
    \n:do {/ip dhcp-server lease remove [find where !dynamic]} on-error={}\r\
    \n:do {/ip pool remove [find]} on-error={}\r\
    \n:do {/interface bridge port remove [find where !dynamic]} on-error={}\r\
    \n:do {/interface bridge remove [find where !dynamic]} on-error={}\r\
    \n:do {/ip firewall filter remove [find where !dynamic]} on-error={}\r\
    \n:do {/ip firewall nat remove [find where !dynamic]} on-error={}\r\
    \n:do {/ip firewall mangle remove [find where !dynamic]} on-error={}\r\
    \n:do {/ip firewall address-list remove [find where !dynamic]} on-error={}\r\
    \n:do {/ip route remove [find where !dynamic]} on-error={}\r\
    \n:do {/routing table remove [find where !dynamic]} on-error={}\r\
    \n:do {/routing rule remove [find]} on-error={}\r\
    \n:do {/interface vlan remove [find where !dynamic]} on-error={}\r\
    \n:do {/interface list member remove [find where !dynamic]} on-error={}\r\
    \n:do {/interface list remove [find where !builtin]} on-error={}\r\
    \n:do {/interface pppoe-client remove [find]} on-error={}\r\
    \n:do {/interface ppp-client remove [find]} on-error={}\r\
    \n:do {/interface pptp-client remove [find]} on-error={}\r\
    \n:do {/interface l2tp-client remove [find]} on-error={}\r\
    \n\r\
    \n# Rename physical interfaces back to default names and clear comments\r\
    \n:foreach i in=[/interface find where (type=ether or type=sfp or type=sfp-plus)] do={\r\
    \n    :local defName [/interface get \$i default-name]\r\
    \n    :local curName [/interface get \$i name]\r\
    \n    :local curComment [/interface get \$i comment]\r\
    \n    :if (\$curName != \$defName) do={\r\
    \n        /interface set \$i name=\$defName\r\
    \n    }\r\
    \n    :if (\$curComment != \"\") do={\r\
    \n        /interface set \$i comment=\"\"\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n# --- DATA COLLECTION: ADMINISTRATOR ACCOUNT & PASSWORD ---\r\
    \n:put \"\\n---------- Router Administrator Security ----------\"\r\
    \n\r\
    \n:local hasDefaultAdmin ([:len [/user find where name=\"admin\"]] > 0)\r\
    \n:local adminMode \"update_user\"\r\
    \n:local adminUser \"admin\"\r\
    \n:local adminPass \"\"\r\
    \n\r\
    \n:local validAdminName false\r\
    \n:while (\$validAdminName = false) do={\r\
    \n    :if (\$hasDefaultAdmin) do={\r\
    \n        :put \"\\nEnter a NEW administrator username (group 'full') to replace 'admin'\"\r\
    \n        :put \"(or press Enter to keep 'admin' and set a new password for it):\"\r\
    \n    } else={\r\
    \n        :put \"\\nDefault 'admin' account is already absent.\"\r\
    \n        :put \"Enter a username to create/update a 'full' administrator (or press Enter to keep existing accounts unchanged):\"\r\
    \n    }\r\
    \n    :local rawUser [/terminal ask]\r\
    \n    :if ([:len \$rawUser] = 0) do={\r\
    \n        :if (\$hasDefaultAdmin) do={\r\
    \n            :set adminMode \"update_user\"\r\
    \n            :set adminUser \"admin\"\r\
    \n            :put \"   -> Keeping username 'admin' (password change required).\"\r\
    \n        } else={\r\
    \n            :set adminMode \"skip\"\r\
    \n            :set adminUser \"\"\r\
    \n            :put \"   -> Keeping existing administrator accounts unchanged.\"\r\
    \n        }\r\
    \n        :set validAdminName true\r\
    \n    } else={\r\
    \n        :if ([:len \$rawUser] <= 32 && (\$rawUser ~ \"^[A-Za-z0-9_.-]+\\\$\")) do={\r\
    \n            :if (\$rawUser = \"admin\") do={\r\
    \n                :set adminMode \"update_user\"\r\
    \n                :set adminUser \"admin\"\r\
    \n                :put \"   -> Username 'admin' selected (password change required).\"\r\
    \n            } else={\r\
    \n                :if (\$hasDefaultAdmin) do={\r\
    \n                    :set adminMode \"replace_admin\"\r\
    \n                    :put \"   -> New administrator '\$rawUser' will be created and default 'admin' will be removed.\"\r\
    \n                } else={\r\
    \n                    :set adminMode \"update_user\"\r\
    \n                    :put \"   -> Administrator '\$rawUser' will be created/updated.\"\r\
    \n                }\r\
    \n                :set adminUser \$rawUser\r\
    \n            }\r\
    \n            :set validAdminName true\r\
    \n        } else={\r\
    \n            :put \"Error: Username must be 1-32 characters using only Latin letters (A-Z, a-z), digits (0-9), '_', '.' or '-'!\"\r\
    \n        }\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n:if (\$adminMode != \"skip\") do={\r\
    \n    :local upperSet \"ABCDEFGHIJKLMNOPQRSTUVWXYZ\"\r\
    \n    :local lowerSet \"abcdefghijklmnopqrstuvwxyz\"\r\
    \n    :local digitSet \"0123456789\"\r\
    \n    :local specialSet \"!@#\\\$%^&*()_-+=[]{}:;.,/~<>|\"\r\
    \n\r\
    \n    :put \"\\nPassword complexity requirements for '\$adminUser':\"\r\
    \n    :put \"  - Minimum 8 characters\"\r\
    \n    :put \"  - At least 1 uppercase Latin letter (A-Z)\"\r\
    \n    :put \"  - At least 1 lowercase Latin letter (a-z)\"\r\
    \n    :put \"  - At least 1 digit (0-9)\"\r\
    \n    :put \"  - At least 1 special character from the allowed list:\"\r\
    \n    :put \"    ! @ # \\\$ % ^ & * ( ) _ - + = [ ] { } : ; . , / ~ < > |\"\r\
    \n    :put \"    (Note: '\?' is not supported because RouterOS terminal intercepts it for help)\"\r\
    \n\r\
    \n    :local validPass false\r\
    \n    :while (\$validPass = false) do={\r\
    \n        :put \"\\nEnter new password for '\$adminUser':\"\r\
    \n        :local pass1 [/terminal ask]\r\
    \n        :local pLen [:len \$pass1]\r\
    \n\r\
    \n        :if (\$pLen < 8) do={\r\
    \n            :put \"Error: Password is too short (\$pLen chars). Minimum length is 8 characters!\"\r\
    \n        } else={\r\
    \n            :local hasUpper false\r\
    \n            :local hasLower false\r\
    \n            :local hasDigit false\r\
    \n            :local hasSpecial false\r\
    \n            :local hasInvalid false\r\
    \n            :local badChar \"\"\r\
    \n\r\
    \n            :for idx from=0 to=(\$pLen - 1) do={\r\
    \n                :local ch [:pick \$pass1 \$idx (\$idx + 1)]\r\
    \n                :if ([:typeof [:find \$upperSet \$ch]] = \"num\") do={\r\
    \n                    :set hasUpper true\r\
    \n                } else={\r\
    \n                    :if ([:typeof [:find \$lowerSet \$ch]] = \"num\") do={\r\
    \n                        :set hasLower true\r\
    \n                    } else={\r\
    \n                        :if ([:typeof [:find \$digitSet \$ch]] = \"num\") do={\r\
    \n                            :set hasDigit true\r\
    \n                        } else={\r\
    \n                            :if ([:typeof [:find \$specialSet \$ch]] = \"num\") do={\r\
    \n                                :set hasSpecial true\r\
    \n                            } else={\r\
    \n                                :set hasInvalid true\r\
    \n                                :if (\$badChar = \"\") do={ :set badChar \$ch }\r\
    \n                            }\r\
    \n                        }\r\
    \n                    }\r\
    \n                }\r\
    \n            }\r\
    \n\r\
    \n            :if (\$hasInvalid) do={\r\
    \n                :put \"Error: Password contains unsupported character '\$badChar' (check keyboard layout, spaces, quotes or backslash)!\"\r\
    \n                :put \"Allowed special characters: ! @ # \\\$ % ^ & * ( ) _ - + = [ ] { } : ; . , / ~ < > |\"\r\
    \n            } else={\r\
    \n                :if (!\$hasUpper || !\$hasLower || !\$hasDigit || !\$hasSpecial) do={\r\
    \n                    :if (!\$hasUpper) do={ :put \"Error: Password must include at least 1 uppercase letter (A-Z)!\" }\r\
    \n                    :if (!\$hasLower) do={ :put \"Error: Password must include at least 1 lowercase letter (a-z)!\" }\r\
    \n                    :if (!\$hasDigit) do={ :put \"Error: Password must include at least 1 digit (0-9)!\" }\r\
    \n                    :if (!\$hasSpecial) do={\r\
    \n                        :put \"Error: Password must include at least 1 special character from:\"\r\
    \n                        :put \"       ! @ # \\\$ % ^ & * ( ) _ - + = [ ] { } : ; . , / ~ < > |\"\r\
    \n                    }\r\
    \n                } else={\r\
    \n                    :put \"Re-enter password for '\$adminUser' to confirm:\"\r\
    \n                    :local pass2 [/terminal ask]\r\
    \n                    :if (\$pass1 != \$pass2) do={\r\
    \n                        :put \"Error: Passwords do not match! Please enter the password again.\"\r\
    \n                    } else={\r\
    \n                        :set adminPass \$pass1\r\
    \n                        :set validPass true\r\
    \n                        :put \"   -> Password accepted and verified.\"\r\
    \n                    }\r\
    \n                }\r\
    \n            }\r\
    \n        }\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n# --- DATA COLLECTION: WAN ---\r\
    \n:put \"\\n---------- WAN configuration ----------\"\r\
    \n\r\
    \n:local wanCount 0\r\
    \n:while (\$wanCount < 2 || \$wanCount > 4) do={\r\
    \n    :put \"\\nEnter the number of WAN interfaces (2-4):\"\r\
    \n    :local rawCnt [:tonum [/terminal ask]]\r\
    \n    :if ([:typeof \$rawCnt] = \"num\") do={\r\
    \n        :set wanCount \$rawCnt\r\
    \n    }\r\
    \n    :if (\$wanCount < 2 || \$wanCount > 4) do={\r\
    \n        :put \"Error: Please enter a number from 2 to 4!\"\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local wanName (\"WAN\" . \$i)\r\
    \n    :put \"\\n--- Settings for \$wanName ---\"\r\
    \n\r\
    \n    :local physInt \"\"\r\
    \n    :local isVlan \"\"\r\
    \n    :local vlanId 0\r\
    \n    :local validWanPort false\r\
    \n\r\
    \n    :while (\$validWanPort = false) do={\r\
    \n        :local validInt false\r\
    \n        :while (\$validInt = false) do={\r\
    \n            :put \"Enter physical interface for \$wanName (e.g., ether1, sfp1, sfp-sfpplus1):\"\r\
    \n            :set physInt [/terminal ask]\r\
    \n            :if ([:len \$physInt] > 0 && [:len [/interface find name=\$physInt]] > 0) do={\r\
    \n                :set validInt true\r\
    \n            } else={\r\
    \n                :put \"Error: Interface '\$physInt' does not exist!\"\r\
    \n            }\r\
    \n        }\r\
    \n\r\
    \n        :set isVlan \"\"\r\
    \n        :while (\$isVlan != \"yes\" && \$isVlan != \"no\") do={\r\
    \n            :put \"\\nUse VLAN for \$wanName\? (yes/no):\"\r\
    \n            :set isVlan [/terminal ask]\r\
    \n            :if (\$isVlan != \"yes\" && \$isVlan != \"no\") do={\r\
    \n                :put \"Error: Please answer 'yes' or 'no'!\"\r\
    \n            }\r\
    \n        }\r\
    \n\r\
    \n        :set vlanId 0\r\
    \n        :if (\$isVlan = \"yes\") do={\r\
    \n            :while (\$vlanId < 2 || \$vlanId > 4094) do={\r\
    \n                :put \"Enter VLAN ID (2-4094):\"\r\
    \n                :local rawVid [:tonum [/terminal ask]]\r\
    \n                :if ([:typeof \$rawVid] = \"num\") do={\r\
    \n                    :set vlanId \$rawVid\r\
    \n                }\r\
    \n                :if (\$vlanId < 2 || \$vlanId > 4094) do={\r\
    \n                    :put \"Error: VLAN ID must be between 2 and 4094!\"\r\
    \n                }\r\
    \n            }\r\
    \n        }\r\
    \n\r\
    \n        # Check for conflicts with previously configured WANs\r\
    \n        :local conflict false\r\
    \n        :if (\$i > 1) do={\r\
    \n            :for prev from=1 to=(\$i - 1) do={\r\
    \n                :local prevPhys (\$UserConfig->(\"wan\" . \$prev . \"_phys\"))\r\
    \n                :local prevVlan (\$UserConfig->(\"wan\" . \$prev . \"_vlan\"))\r\
    \n                :local prevVid (\$UserConfig->(\"wan\" . \$prev . \"_vlanid\"))\r\
    \n                :if (\$physInt = \$prevPhys) do={\r\
    \n                    :if (\$isVlan = \"no\" && \$prevVlan = \"no\") do={\r\
    \n                        :set conflict true\r\
    \n                        :put (\"Error: Untagged interface \" . \$physInt . \" is already used by WAN\" . \$prev . \"!\")\r\
    \n                    }\r\
    \n                    :if (\$isVlan = \"yes\" && \$prevVlan = \"yes\" && \$vlanId = \$prevVid) do={\r\
    \n                        :set conflict true\r\
    \n                        :put (\"Error: VLAN \" . \$vlanId . \" on \" . \$physInt . \" is already used by WAN\" . \$prev . \"!\")\r\
    \n                    }\r\
    \n                }\r\
    \n            }\r\
    \n        }\r\
    \n        :if (!\$conflict) do={\r\
    \n            :set validWanPort true\r\
    \n        }\r\
    \n    }\r\
    \n\r\
    \n    # Optional ISP / Provider name comment\r\
    \n    :local ispComment \"\"\r\
    \n    :local validComment false\r\
    \n    :while (\$validComment = false) do={\r\
    \n        :put \"\\nEnter provider name/comment for \$wanName (optional, e.g., Kyivstar, Starlink; press Enter to skip):\"\r\
    \n        :local rawComment [/terminal ask]\r\
    \n        :if ([:len \$rawComment] = 0) do={\r\
    \n            :set ispComment \"\"\r\
    \n            :set validComment true\r\
    \n        } else={\r\
    \n            :local cleaned \"\"\r\
    \n            :for cIdx from=0 to=([:len \$rawComment] - 1) do={\r\
    \n                :local ch [:pick \$rawComment \$cIdx (\$cIdx + 1)]\r\
    \n                :if (\$ch = \" \") do={ :set ch \"-\" }\r\
    \n                :set cleaned (\$cleaned . \$ch)\r\
    \n            }\r\
    \n            :if (\$cleaned ~ \"^[A-Za-z0-9_-]+\\\$\") do={\r\
    \n                :set ispComment \$cleaned\r\
    \n                :set validComment true\r\
    \n            } else={\r\
    \n                :put \"Error: Use only Latin letters (A-Z, a-z), numbers (0-9), spaces, '-' or '_'!\"\r\
    \n            }\r\
    \n        }\r\
    \n    }\r\
    \n\r\
    \n    :local ispLabel (\"ISP\" . \$i)\r\
    \n    :if ([:len \$ispComment] > 0) do={\r\
    \n        :set ispLabel (\"ISP\" . \$i . \"-\" . \$ispComment)\r\
    \n    }\r\
    \n    :put \"   -> Provider label set to: \$ispLabel\"\r\
    \n\r\
    \n    :local wanType \"\"\r\
    \n    :while (\$wanType != \"dhcp\" && \$wanType != \"static\" && \$wanType != \"pppoe\") do={\r\
    \n        :put \"\\nConnection type for \$wanName (\$ispLabel) (dhcp/static/pppoe):\"\r\
    \n        :set wanType [/terminal ask]\r\
    \n        :if (\$wanType != \"dhcp\" && \$wanType != \"static\" && \$wanType != \"pppoe\") do={\r\
    \n            :put \"Error: Connection type must be dhcp, static, or pppoe!\"\r\
    \n        }\r\
    \n    }\r\
    \n\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_phys\")) \$physInt\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_type\")) \$wanType\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_vlan\")) \$isVlan\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_vlanid\")) \$vlanId\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_label\")) \$ispLabel\r\
    \n\r\
    \n    :if (\$wanType = \"static\") do={\r\
    \n        :local validStaticIp false\r\
    \n        :while (\$validStaticIp = false) do={\r\
    \n            :put \"Enter IP/Mask for \$wanName (e.g., 203.0.113.2/24):\"\r\
    \n            :local rawWip [/terminal ask]\r\
    \n            :local slPos [:find \$rawWip \"/\"]\r\
    \n            :if ([:len \$slPos] > 0) do={\r\
    \n                :local wIpPart [:toip [:pick \$rawWip 0 \$slPos]]\r\
    \n                :local wMaskPart [:tonum [:pick \$rawWip (\$slPos + 1) [:len \$rawWip]]]\r\
    \n                :if ([:typeof \$wIpPart] = \"ip\" && [:typeof \$wMaskPart] = \"num\" && \$wMaskPart >= 1 && \$wMaskPart <= 32) do={\r\
    \n                    :set (\$UserConfig->(\"wan\" . \$i . \"_ip\")) (\$wIpPart . \"/\" . \$wMaskPart)\r\
    \n                    :set validStaticIp true\r\
    \n                }\r\
    \n            }\r\
    \n            :if (!\$validStaticIp) do={\r\
    \n                :put \"Error: Invalid format! Use IP/Mask (e.g., 203.0.113.2/24).\"\r\
    \n            }\r\
    \n        }\r\
    \n\r\
    \n        :local validStaticGw false\r\
    \n        :while (\$validStaticGw = false) do={\r\
    \n            :put \"Enter Gateway IP for \$wanName (e.g., 203.0.113.1):\"\r\
    \n            :local rawWgw [:toip [/terminal ask]]\r\
    \n            :if ([:typeof \$rawWgw] = \"ip\") do={\r\
    \n                :set (\$UserConfig->(\"wan\" . \$i . \"_gw\")) [:tostr \$rawWgw]\r\
    \n                :set validStaticGw true\r\
    \n            } else={\r\
    \n                :put \"Error: Invalid IPv4 gateway address!\"\r\
    \n            }\r\
    \n        }\r\
    \n    }\r\
    \n\r\
    \n    :if (\$wanType = \"pppoe\") do={\r\
    \n        :put \"PPPoE Username:\"\r\
    \n        :set (\$UserConfig->(\"wan\" . \$i . \"_user\")) [/terminal ask]\r\
    \n        :put \"PPPoE Password:\"\r\
    \n        :set (\$UserConfig->(\"wan\" . \$i . \"_pass\")) [/terminal ask]\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n# --- DATA COLLECTION: LAN SUBNETS ---\r\
    \n:put \"\\n---------- LAN configuration ----------\"\r\
    \n\r\
    \n:local lanCount 0\r\
    \n:while (\$lanCount < 1 || \$lanCount > 4) do={\r\
    \n    :put \"\\nEnter the number of LAN networks (1-4):\"\r\
    \n    :local rawLanCnt [:tonum [/terminal ask]]\r\
    \n    :if ([:typeof \$rawLanCnt] = \"num\") do={\r\
    \n        :set lanCount \$rawLanCnt\r\
    \n    }\r\
    \n    :if (\$lanCount < 1 || \$lanCount > 4) do={\r\
    \n        :put \"Error: Please enter a number from 1 to 4!\"\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n:for i from=1 to=\$lanCount do={\r\
    \n    :put \"\\n--- Settings for LAN\$i ---\"\r\
    \n\r\
    \n    # 1. Ask for subnet mask first\r\
    \n    :local lanMask 0\r\
    \n    :while (\$lanMask != 24 && \$lanMask != 23 && \$lanMask != 22) do={\r\
    \n        :put \"Select subnet mask (24, 23 or 22):\"\r\
    \n        :local rawMask [:tonum [/terminal ask]]\r\
    \n        :if ([:typeof \$rawMask] = \"num\") do={\r\
    \n            :set lanMask \$rawMask\r\
    \n        }\r\
    \n        :if (\$lanMask != 24 && \$lanMask != 23 && \$lanMask != 22) do={\r\
    \n            :put \"Error: Mask must be 24, 23, or 22!\"\r\
    \n        }\r\
    \n    }\r\
    \n\r\
    \n    :local netmask 255.255.255.0\r\
    \n    :local wildcard 0.0.0.255\r\
    \n    :if (\$lanMask = 23) do={\r\
    \n        :set netmask 255.255.254.0\r\
    \n        :set wildcard 0.0.1.255\r\
    \n    }\r\
    \n    :if (\$lanMask = 22) do={\r\
    \n        :set netmask 255.255.252.0\r\
    \n        :set wildcard 0.0.3.255\r\
    \n    }\r\
    \n\r\
    \n    # 2. Ask for the first usable IP in the subnet (Gateway IP) and validate\r\
    \n    :local lanIp 0.0.0.0\r\
    \n    :local netAddr 0.0.0.0\r\
    \n    :local bcastAddr 0.0.0.0\r\
    \n    :local validIp false\r\
    \n\r\
    \n    :while (\$validIp = false) do={\r\
    \n        :put \"Enter LAN\$i gateway IP - must be the FIRST IP in /\$lanMask subnet (without /mask, e.g., 192.168.0.1, 10.0.0.1):\"\r\
    \n        :local rawIp [/terminal ask]\r\
    \n        :local parsedIp [:toip \$rawIp]\r\
    \n\r\
    \n        :if ([:typeof \$parsedIp] != \"ip\") do={\r\
    \n            :put \"Error: Invalid IPv4 address format!\"\r\
    \n        } else={\r\
    \n            :set netAddr (\$parsedIp & \$netmask)\r\
    \n            :set bcastAddr (\$netAddr | \$wildcard)\r\
    \n            :local expectedFirstIp (\$netAddr + 1)\r\
    \n            :local isPrivate ((\$parsedIp in 10.0.0.0/8) || (\$parsedIp in 172.16.0.0/12) || (\$parsedIp in 192.168.0.0/16))\r\
    \n\r\
    \n            :if (!\$isPrivate) do={\r\
    \n                :put \"Error: IP must belong to a private range (10.0.0.0/8, 172.16.0.0/12, or 192.168.0.0/16)!\"\r\
    \n            } else={\r\
    \n                :if (\$parsedIp != \$expectedFirstIp) do={\r\
    \n                    :put \"Error: For mask /\$lanMask (subnet \$netAddr/\$lanMask), the first usable IP is \$expectedFirstIp!\"\r\
    \n                } else={\r\
    \n                    :local overlap false\r\
    \n                    :if (\$i > 1) do={\r\
    \n                        :for prev from=1 to=(\$i - 1) do={\r\
    \n                            :local prevNet [:toip (\$UserConfig->(\"lan\" . \$prev . \"_net\"))]\r\
    \n                            :local prevBcast [:toip (\$UserConfig->(\"lan\" . \$prev . \"_bcast\"))]\r\
    \n                            :if ((\$netAddr <= \$prevBcast) && (\$bcastAddr >= \$prevNet)) do={\r\
    \n                                :set overlap true\r\
    \n                                :put (\"Error: Subnet \$netAddr/\$lanMask overlaps with LAN\" . \$prev . \" (\" . (\$UserConfig->(\"lan\" . \$prev . \"_cidr\")) . \")!\")\r\
    \n                            }\r\
    \n                        }\r\
    \n                    }\r\
    \n                    :if (!\$overlap) do={\r\
    \n                        :set lanIp \$parsedIp\r\
    \n                        :set validIp true\r\
    \n                    }\r\
    \n                }\r\
    \n            }\r\
    \n        }\r\
    \n    }\r\
    \n\r\
    \n    :local poolRange ((\$netAddr + 20) . \"-\" . (\$bcastAddr - 1))\r\
    \n    :local cidr (\$netAddr . \"/\" . \$lanMask)\r\
    \n    :put \"   -> Accepted: Gateway \$lanIp | Subnet \$cidr | DHCP Pool \$poolRange\"\r\
    \n\r\
    \n    :set (\$UserConfig->(\"lan\" . \$i . \"_ip\")) [:tostr \$lanIp]\r\
    \n    :set (\$UserConfig->(\"lan\" . \$i . \"_mask\")) [:tostr \$lanMask]\r\
    \n    :set (\$UserConfig->(\"lan\" . \$i . \"_net\")) [:tostr \$netAddr]\r\
    \n    :set (\$UserConfig->(\"lan\" . \$i . \"_bcast\")) [:tostr \$bcastAddr]\r\
    \n    :set (\$UserConfig->(\"lan\" . \$i . \"_cidr\")) \$cidr\r\
    \n    :set (\$UserConfig->(\"lan\" . \$i . \"_pool\")) \$poolRange\r\
    \n\r\
    \n    # 3. Ask for WAN priorities with duplicate/range validation\r\
    \n    :local usedWans [:toarray \"\"]\r\
    \n    :for p from=1 to=\$wanCount do={\r\
    \n        :local pWan 0\r\
    \n        :local validPrio false\r\
    \n        :while (\$validPrio = false) do={\r\
    \n            :put \"Enter WAN number (1-\$wanCount) for LAN\$i Priority \$p:\"\r\
    \n            :local rawPrio [:tonum [/terminal ask]]\r\
    \n            :if ([:typeof \$rawPrio] = \"num\") do={\r\
    \n                :set pWan \$rawPrio\r\
    \n            } else={\r\
    \n                :set pWan 0\r\
    \n            }\r\
    \n            :if (\$pWan < 1 || \$pWan > \$wanCount) do={\r\
    \n                :put \"Error: Enter a number between 1 and \$wanCount!\"\r\
    \n            } else={\r\
    \n                :if ((\$usedWans->(\"wan\" . \$pWan)) = true) do={\r\
    \n                    :put (\"Error: WAN\" . \$pWan . \" (\" . (\$UserConfig->(\"wan\" . \$pWan . \"_label\")) . \") is already assigned to a higher priority for LAN\" . \$i . \"!\")\r\
    \n                } else={\r\
    \n                    :set (\$usedWans->(\"wan\" . \$pWan)) true\r\
    \n                    :set validPrio true\r\
    \n                }\r\
    \n            }\r\
    \n        }\r\
    \n        :set (\$UserConfig->(\"lan\" . \$i . \"_prio\" . \$p)) \$pWan\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n# --- DATA COLLECTION: LAN ETHERNET PORTS (ether1..ether24) ---\r\
    \n:put \"\\n---------- LAN Ethernet Port Assignment (ether1..ether24) ----------\"\r\
    \n\r\
    \n:local autoAssignLan1 \"no\"\r\
    \n:if (\$lanCount = 1) do={\r\
    \n    :local freePureCount 0\r\
    \n    :for p from=1 to=24 do={\r\
    \n        :local pName (\"ether\" . \$p)\r\
    \n        :if ([:len [/interface find where name=\$pName]] > 0) do={\r\
    \n            :local usedAnyWan false\r\
    \n            :for w from=1 to=\$wanCount do={\r\
    \n                :if ((\$UserConfig->(\"wan\" . \$w . \"_phys\")) = \$pName) do={\r\
    \n                    :set usedAnyWan true\r\
    \n                }\r\
    \n            }\r\
    \n            :if (!\$usedAnyWan) do={\r\
    \n                :set freePureCount (\$freePureCount + 1)\r\
    \n            }\r\
    \n        }\r\
    \n    }\r\
    \n    :if (\$freePureCount > 0) do={\r\
    \n        :set autoAssignLan1 \"\"\r\
    \n        :while (\$autoAssignLan1 != \"yes\" && \$autoAssignLan1 != \"no\") do={\r\
    \n            :put \"\\nOnly 1 LAN configured (LAN1). Automatically assign all \$freePureCount unused Ethernet ports to bridge-LAN1\? (yes/no):\"\r\
    \n            :set autoAssignLan1 [/terminal ask]\r\
    \n            :if (\$autoAssignLan1 != \"yes\" && \$autoAssignLan1 != \"no\") do={\r\
    \n                :put \"Error: Please answer 'yes' or 'no'!\"\r\
    \n            }\r\
    \n        }\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n:for p from=1 to=24 do={\r\
    \n    :local pName (\"ether\" . \$p)\r\
    \n    :if ([:len [/interface find where name=\$pName]] > 0) do={\r\
    \n        :local isUntaggedWan false\r\
    \n        :local hasWanVlan false\r\
    \n        :local wanOwner \"\"\r\
    \n\r\
    \n        :for w from=1 to=\$wanCount do={\r\
    \n            :if ((\$UserConfig->(\"wan\" . \$w . \"_phys\")) = \$pName) do={\r\
    \n                :if ((\$UserConfig->(\"wan\" . \$w . \"_vlan\")) = \"yes\") do={\r\
    \n                    :set hasWanVlan true\r\
    \n                } else={\r\
    \n                    :set isUntaggedWan true\r\
    \n                    :set wanOwner (\$UserConfig->(\"wan\" . \$w . \"_label\"))\r\
    \n                }\r\
    \n            }\r\
    \n        }\r\
    \n\r\
    \n        :if (\$isUntaggedWan) do={\r\
    \n            :put \"   [Skip] \$pName is used as untagged WAN (\$wanOwner)\"\r\
    \n            :set (\$UserConfig->(\"port_\" . \$pName)) 0\r\
    \n        } else={\r\
    \n            :if (\$lanCount = 1 && \$autoAssignLan1 = \"yes\" && !\$hasWanVlan) do={\r\
    \n                :set (\$UserConfig->(\"port_\" . \$pName)) 1\r\
    \n                :put \"   -> \$pName assigned to bridge-LAN1\"\r\
    \n            } else={\r\
    \n                :local selLan -1\r\
    \n                :local validPortSel false\r\
    \n                :while (\$validPortSel = false) do={\r\
    \n                    :if (\$hasWanVlan) do={\r\
    \n                        :put \"Assign \$pName [carries WAN VLAN] to LAN number (1-\$lanCount, or 0 to leave unassigned):\"\r\
    \n                    } else={\r\
    \n                        :put \"Assign \$pName to LAN number (1-\$lanCount, or 0 to leave unassigned):\"\r\
    \n                    }\r\
    \n                    :local rawSel [/terminal ask]\r\
    \n                    :if ([:len \$rawSel] > 0) do={\r\
    \n                        :local numSel [:tonum \$rawSel]\r\
    \n                        :if ([:typeof \$numSel] = \"num\" && \$numSel >= 0 && \$numSel <= \$lanCount) do={\r\
    \n                            :set selLan \$numSel\r\
    \n                            :set validPortSel true\r\
    \n                        }\r\
    \n                    }\r\
    \n                    :if (!\$validPortSel) do={\r\
    \n                        :put \"Error: Enter a LAN number from 1 to \$lanCount, or 0 to skip!\"\r\
    \n                    }\r\
    \n                }\r\
    \n                :set (\$UserConfig->(\"port_\" . \$pName)) \$selLan\r\
    \n                :if (\$selLan = 0) do={\r\
    \n                    :put \"   -> \$pName left unassigned\"\r\
    \n                } else={\r\
    \n                    :put \"   -> \$pName will be added to bridge-LAN\$selLan\"\r\
    \n                }\r\
    \n            }\r\
    \n        }\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n:put \"\\n--- Data collection finished. Starting Construction Phase ---\\n\"\r\
    \n\r\
    \n# --- CONSTRUCTION ---\r\
    \n:put \"[2/11] Pre-WAN Security Hardening (Accounts, Services & Input Firewall)...\"\r\
    \n# 1. Disable insecure/unused services BEFORE any WAN IP address goes live\r\
    \n/ip service set ftp disabled=yes\r\
    \n/ip service set telnet disabled=yes\r\
    \n/ip service set www disabled=yes\r\
    \n/ip service set api disabled=yes\r\
    \n/ip service set api-ssl disabled=yes\r\
    \n\r\
    \n# 2. Apply strong password & new administrator account BEFORE WAN interfaces are activated\r\
    \n:if (\$adminMode = \"replace_admin\") do={\r\
    \n    :if ([:len [/user find where name=\$adminUser]] > 0) do={\r\
    \n        /user set [find name=\$adminUser] group=full password=\$adminPass disabled=no\r\
    \n    } else={\r\
    \n        /user add name=\$adminUser group=full password=\$adminPass disabled=no\r\
    \n    }\r\
    \n    # Protect 'admin' with the new password during construction; 'admin' will be deleted at Step [11/11]\r\
    \n    :if ([:len [/user find where name=\"admin\"]] > 0) do={\r\
    \n        /user set [find name=\"admin\"] password=\$adminPass\r\
    \n    }\r\
    \n}\r\
    \n:if (\$adminMode = \"update_user\") do={\r\
    \n    :if ([:len [/user find where name=\$adminUser]] > 0) do={\r\
    \n        /user set [find name=\$adminUser] group=full password=\$adminPass disabled=no\r\
    \n    } else={\r\
    \n        /user add name=\$adminUser group=full password=\$adminPass disabled=no\r\
    \n    }\r\
    \n}\r\
    \n# Wipe plaintext password variable from local memory immediately after use\r\
    \n:set adminPass \"\"\r\
    \n\r\
    \n# 3. Create Interface Lists & Input Firewall BEFORE WAN IPs/DHCP/PPPoE are attached\r\
    \n/interface list add name=WAN\r\
    \n/interface list add name=LAN\r\
    \n\r\
    \n/ip firewall filter add action=accept chain=input comment=\"ping allow\" in-interface-list=WAN protocol=icmp\r\
    \n/ip firewall filter add action=accept chain=input comment=\"established, related, untracked\" connection-state=established,related,untracked\r\
    \n/ip firewall filter add action=drop chain=input comment=\"invalid\" connection-state=invalid\r\
    \n# Temporary L2 broadcast MAC-Winbox rule (non-routable from Internet) keeps Winbox alive if plugged into a WAN port during setup\r\
    \n/ip firewall filter add action=accept chain=input comment=\"TEMP_MAC_WINBOX_SETUP\" dst-address=255.255.255.255 dst-port=20561 protocol=udp\r\
    \n/ip firewall filter add action=drop chain=input comment=\"ALL from WAN\" in-interface-list=WAN\r\
    \n\r\
    \n:put \"[3/11] Creating LAN Bridges...\"\r\
    \n:for i from=1 to=\$lanCount do={\r\
    \n    /interface bridge add name=(\"bridge-LAN\" . \$i) comment=(\"LAN\" . \$i . \" (\" . (\$UserConfig->(\"lan\" . \$i . \"_cidr\")) . \")\")\r\
    \n    /interface list member add interface=(\"bridge-LAN\" . \$i) list=LAN\r\
    \n    /ip address add address=((\$UserConfig->(\"lan\" . \$i . \"_ip\")) . \"/\" . (\$UserConfig->(\"lan\" . \$i . \"_mask\"))) interface=(\"bridge-LAN\" . \$i) comment=(\"Gateway LAN\" . \$i)\r\
    \n    /routing table add name=(\"rtab-LAN\" . \$i) fib\r\
    \n}\r\
    \n\r\
    \n:put \"[4/11] Configuring WAN Interfaces and Renaming...\"\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local basePhys (\$UserConfig->(\"wan\" . \$i . \"_phys\"))\r\
    \n    :local ispLabel (\$UserConfig->(\"wan\" . \$i . \"_label\"))\r\
    \n    :local currentPhys \"\"\r\
    \n\r\
    \n    # Determine the current port name (if it has already been renamed by an earlier WAN)\r\
    \n    :if ([:len [/interface find name=\$basePhys]] > 0) do={\r\
    \n        :set currentPhys \$basePhys\r\
    \n    } else={\r\
    \n        :set currentPhys [/interface get [find name~(\"^\" . \$basePhys . \"-WAN\")] name]\r\
    \n    }\r\
    \n\r\
    \n    :local finalInt \"\"\r\
    \n\r\
    \n    :if ((\$UserConfig->(\"wan\" . \$i . \"_vlan\")) = \"yes\") do={\r\
    \n        :local vId (\$UserConfig->(\"wan\" . \$i . \"_vlanid\"))\r\
    \n        :set finalInt (\"vlan\" . \$vId . \"-WAN\" . \$i)\r\
    \n        /interface vlan add name=\$finalInt vlan-id=\$vId interface=\$currentPhys comment=\$ispLabel\r\
    \n    } else={\r\
    \n        :if (\$currentPhys = \$basePhys) do={\r\
    \n            :set finalInt (\$basePhys . \"-WAN\" . \$i)\r\
    \n            /interface set [find name=\$currentPhys] name=\$finalInt comment=\$ispLabel\r\
    \n        } else={\r\
    \n            :set finalInt \$currentPhys\r\
    \n        }\r\
    \n    }\r\
    \n\r\
    \n    :local wType (\$UserConfig->(\"wan\" . \$i . \"_type\"))\r\
    \n    :local gatewayVal \$finalInt\r\
    \n\r\
    \n    # Add interface to WAN list BEFORE enabling IP/DHCP/PPPoE so Input Firewall protects it from millisecond zero\r\
    \n    /interface list member add interface=\$finalInt list=WAN\r\
    \n\r\
    \n    :if (\$wType = \"dhcp\") do={\r\
    \n        /ip dhcp-client add interface=\$finalInt add-default-route=no use-peer-dns=no use-peer-ntp=no disabled=no comment=\$ispLabel \\\r\
    \n            script=\":if (\\\$bound = 1 && [:len \\\$\\\"gateway-address\\\"] > 0) do={\\r\\n    :local isp \\\"\$ispLabel\\\"\\r\\n    :local checkRoute [/ip route find where comment=(\\\$isp . \\\"-check\\\")]\\r\\n    :if ([:len \\\$checkRoute] > 0) do={\\r\\n        :local runGateway [/ip route get (\\\$checkRoute->0) gateway]\\r\\n        :local newGateway (\\\$\\\"gateway-address\\\" . \\\"%\\\" . \\\$\\\"interface\\\")\\r\\n        :if (\\\$newGateway != \\\$runGateway) do={\\r\\n            /ip route set [find where comment=\\\$isp] gateway=\\\$newGateway\\r\\n            /ip route set \\\$checkRoute gateway=\\\$newGateway\\r\\n        }\\r\\n    }\\r\\n}\"\r\
    \n    }\r\
    \n    :if (\$wType = \"static\") do={\r\
    \n        /ip address add address=(\$UserConfig->(\"wan\" . \$i . \"_ip\")) interface=\$finalInt comment=\$ispLabel\r\
    \n        :set gatewayVal (\$UserConfig->(\"wan\" . \$i . \"_gw\"))\r\
    \n    }\r\
    \n    :if (\$wType = \"pppoe\") do={\r\
    \n        :local pppoeName (\"pppoe-WAN\" . \$i)\r\
    \n        /interface pppoe-client add name=\$pppoeName interface=\$finalInt user=(\$UserConfig->(\"wan\" . \$i . \"_user\")) password=(\$UserConfig->(\"wan\" . \$i . \"_pass\")) add-default-route=no disabled=yes comment=\$ispLabel\r\
    \n        /interface list member add interface=\$pppoeName list=WAN\r\
    \n        /interface pppoe-client enable \$pppoeName\r\
    \n        :set gatewayVal \$pppoeName\r\
    \n    }\r\
    \n\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_active_gw\")) \$gatewayVal\r\
    \n}\r\
    \n\r\
    \n:put \"[5/11] Initializing Routing & RPDB Routing Rules...\"\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local ispLabel (\$UserConfig->(\"wan\" . \$i . \"_label\"))\r\
    \n    :local gw (\$UserConfig->(\"wan\" . \$i . \"_active_gw\"))\r\
    \n    /routing table add name=(\"rtab-ISP\" . \$i) fib\r\
    \n    /ip route add disabled=no comment=\$ispLabel distance=(\$i * 10) dst-address=0.0.0.0/0 gateway=\$gw routing-table=main\r\
    \n    /ip route add disabled=no comment=(\$ispLabel . \"-check\") distance=1 dst-address=0.0.0.0/0 gateway=\$gw routing-table=(\"rtab-ISP\" . \$i)\r\
    \n}\r\
    \n\r\
    \n:for l from=1 to=\$lanCount do={\r\
    \n    :for p from=1 to=\$wanCount do={\r\
    \n        :local pWan (\$UserConfig->(\"lan\" . \$l . \"_prio\" . \$p))\r\
    \n        :local pLabel (\$UserConfig->(\"wan\" . \$pWan . \"_label\"))\r\
    \n        :local dist (\$p * 10)\r\
    \n        :local gw (\$UserConfig->(\"wan\" . \$pWan . \"_active_gw\"))\r\
    \n        /ip route add disabled=no comment=\$pLabel distance=\$dist dst-address=0.0.0.0/0 gateway=\$gw routing-table=(\"rtab-LAN\" . \$l)\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n# 1. Netwatch check hosts MUST always go via their dedicated ISP table (highest RPDB priority)\r\
    \n:local checkHosts {\"9.9.9.9\"; \"1.1.1.1\"; \"8.8.4.4\"; \"208.67.222.222\"}\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local host (\$checkHosts->(\$i - 1))\r\
    \n    :local ispLabel (\$UserConfig->(\"wan\" . \$i . \"_label\"))\r\
    \n    /routing rule add disabled=no action=lookup-only-in-table dst-address=(\$host . \"/32\") table=(\"rtab-ISP\" . \$i) comment=(\"Force Netwatch host via \" . \$ispLabel)\r\
    \n}\r\
    \n\r\
    \n# 2. Local & Inter-LAN destinations stay in 'main' table (enables router access & optional shared devices)\r\
    \n:for l from=1 to=\$lanCount do={\r\
    \n    :local cidr (\$UserConfig->(\"lan\" . \$l . \"_cidr\"))\r\
    \n    /routing rule add disabled=no action=lookup-only-in-table dst-address=\$cidr table=main comment=(\"Keep destination LAN\" . \$l . \" in main table\")\r\
    \n}\r\
    \n\r\
    \n# 3. Policy Based Routing per LAN subnet (100% FastTrack compatible, replaces Mangle)\r\
    \n:for l from=1 to=\$lanCount do={\r\
    \n    :local cidr (\$UserConfig->(\"lan\" . \$l . \"_cidr\"))\r\
    \n    /routing rule add disabled=no action=lookup src-address=\$cidr table=(\"rtab-LAN\" . \$l) comment=(\"Policy route for LAN\" . \$l)\r\
    \n}\r\
    \n\r\
    \n:put \"[6/11] Configuring High-Density DNS & DHCP Servers (200-500+ clients)...\"\r\
    \n# Scale DNS cache & ARP neighbor table dynamically based on router RAM\r\
    \n:local totalRam [:tonum [/system resource get total-memory]]\r\
    \n:local dnsCache \"16384KiB\"\r\
    \n:local maxNeigh 8192\r\
    \n:if ([:typeof \$totalRam] = \"num\") do={\r\
    \n    :if (\$totalRam >= 500000000) do={\r\
    \n        :set dnsCache \"32768KiB\"\r\
    \n        :set maxNeigh 16384\r\
    \n    } else={\r\
    \n        :if (\$totalRam < 200000000) do={\r\
    \n            :set dnsCache \"8192KiB\"\r\
    \n            :set maxNeigh 4096\r\
    \n        }\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n# Upstream DNS servers intentionally avoid Netwatch probe hosts (9.9.9.9, 1.1.1.1, 8.8.4.4, 208.67.222.222)\r\
    \n# so all DNS resolvers route via main table and fail over cleanly across all WANs.\r\
    \n/ip dns set allow-remote-requests=yes servers=8.8.8.8,1.0.0.1,208.67.220.220 \\\r\
    \n    cache-size=\$dnsCache cache-max-ttl=1d \\\r\
    \n    max-concurrent-queries=1000 max-concurrent-tcp-sessions=200 \\\r\
    \n    query-server-timeout=1s query-total-timeout=5s\r\
    \n:put \"   -> DNS tuned: cache-size=\$dnsCache, max-queries=1000, max-tcp-sessions=200\"\r\
    \n\r\
    \n:for i from=1 to=\$lanCount do={\r\
    \n    :local lanIp (\$UserConfig->(\"lan\" . \$i . \"_ip\"))\r\
    \n    :local networkAddr (\$UserConfig->(\"lan\" . \$i . \"_cidr\"))\r\
    \n    :local poolRange (\$UserConfig->(\"lan\" . \$i . \"_pool\"))\r\
    \n    :local bridgeName (\"bridge-LAN\" . \$i)\r\
    \n    :local poolName (\"pool-LAN\" . \$i)\r\
    \n\r\
    \n    :put \"   -> Creating DHCP for \$bridgeName (Subnet: \$networkAddr, Range: \$poolRange, Lease: 4h)\"\r\
    \n\r\
    \n    /ip pool add name=\$poolName ranges=\$poolRange\r\
    \n    /ip dhcp-server add address-pool=\$poolName interface=\$bridgeName name=(\"dhcp-LAN\" . \$i) lease-time=4h authoritative=yes disabled=no\r\
    \n    /ip dhcp-server network add address=\$networkAddr gateway=\$lanIp dns-server=\$lanIp comment=(\"Network for LAN\" . \$i)\r\
    \n}\r\
    \n\r\
    \n:put \"[7/11] High-Density Conntrack, ARP, Forward Firewall (with FastTrack) & NAT...\"\r\
    \n# Optimize ARP table & Conntrack timeouts for 200-500 NAT clients (RFC 5382 2h TCP timeout prevents 24h zombie sessions)\r\
    \n:do { /ip settings set max-neighbor-entries=\$maxNeigh arp-timeout=5m allow-fast-path=yes } on-error={}\r\
    \n:do {\r\
    \n    /ip firewall connection tracking set tcp-established-timeout=2h \\\r\
    \n        udp-timeout=20s udp-stream-timeout=2m\r\
    \n} on-error={}\r\
    \n\r\
    \n:for i from=1 to=\$lanCount do={\r\
    \n    /ip firewall address-list add address=(\$UserConfig->(\"lan\" . \$i . \"_cidr\")) list=lan_subnets comment=(\"Subnet LAN\" . \$i)\r\
    \n}\r\
    \n\r\
    \n# Universal FastTrack (works across all RouterOS architectures & v7.21+ CLI parser)\r\
    \n/ip firewall filter add action=fasttrack-connection chain=forward comment=\"FastTrack established & related\" connection-state=established,related\r\
    \n# Enable L3HW FastTrack offload dynamically ONLY on devices whose switch chip supports it (e.g., CRS3xx / CCR2xxx)\r\
    \n:execute \"/ip firewall filter set [find where action=\\\"fasttrack-connection\\\"] hw-offload=yes\"\r\
    \n\r\
    \n/ip firewall filter add action=accept chain=forward comment=\"established, related, untracked\" connection-state=established,related,untracked\r\
    \n/ip firewall filter add action=drop chain=forward comment=\"invalid\" connection-state=invalid\r\
    \n/ip firewall filter add action=drop chain=forward comment=\"Isolate LANs from each other (place shared device accept rules above)\" in-interface-list=LAN out-interface-list=LAN\r\
    \n/ip firewall filter add action=drop chain=forward comment=\"ALL new not dstnat'ed from WAN\" connection-nat-state=!dstnat connection-state=new in-interface-list=WAN\r\
    \n\r\
    \n/ip firewall nat add action=masquerade chain=srcnat out-interface-list=WAN\r\
    \n\r\
    \n:put \"[8/11] Scripts (Fail-Open Route Manager & Live ISP Dashboard)...\"\r\
    \n/system script add dont-require-permissions=yes name=clear_conn source=\":if ([:len [/system/script/job/find where script=\\\"clear_conn\\\"]] <= 2) do={\\r\\n    :if ([:len [/system/script/job/find where script=\\\"clear_conn\\\"]] > 1) do={\\r\\n        :delay 3s\\r\\n    }\\r\\n\\r\\n    # --- Phase 1: Inspect all ISP Netwatch probes & classify health ---\\r\\n    :local nwIds [/tool/netwatch/find where (comment~\\\"^ISP[1-4]\\\\\\\$\\\" or comment~\\\"^ISP[1-4]-\\\")]\\r\\n    :local upCount 0\\r\\n    :local partialCount 0\\r\\n    :local ispMap [:toarray \\\"\\\"]\\r\\n    :local stMap [:toarray \\\"\\\"]\\r\\n    :local lossMap [:toarray \\\"\\\"]\\r\\n    :local nIdx 0\\r\\n\\r\\n    :foreach nwId in=\\\$nwIds do={\\r\\n        :local isp [/tool/netwatch/get \\\$nwId comment]\\r\\n        :local st [:tostr [/tool/netwatch/get \\\$nwId status]]\\r\\n        :local sent 0\\r\\n        :local lossCnt 0\\r\\n        :local lossPct 0\\r\\n        :do { :set sent [:tonum [/tool/netwatch/get \\\$nwId sent-count]] } on-error={}\\r\\n        :do { :set lossCnt [:tonum [/tool/netwatch/get \\\$nwId loss-count]] } on-error={}\\r\\n        :if ([:typeof \\\$sent] != \\\"num\\\") do={ :set sent 0 }\\r\\n        :if ([:typeof \\\$lossCnt] != \\\"num\\\") do={ :set lossCnt 0 }\\r\\n\\r\\n        :if (\\\$sent > 0) do={\\r\\n            :set lossPct ((\\\$lossCnt * 100) / \\\$sent)\\r\\n        } else={\\r\\n            :local lpRaw \\\"\\\"\\r\\n            :do { :set lpRaw [:tostr [/tool/netwatch/get \\\$nwId loss-percent]] } on-error={}\\r\\n            :if ([:len \\\$lpRaw] > 0) do={\\r\\n                :local dPos [:find \\\$lpRaw \\\".\\\"]\\r\\n                :if ([:typeof \\\$dPos] = \\\"num\\\") do={\\r\\n                    :set lossPct [:tonum [:pick \\\$lpRaw 0 \\\$dPos]]\\r\\n                } else={\\r\\n                    :set lossPct [:tonum \\\$lpRaw]\\r\\n                }\\r\\n                :if ([:typeof \\\$lossPct] != \\\"num\\\") do={ :set lossPct 0 }\\r\\n            } else={\\r\\n                :if (\\\$st = \\\"down\\\") do={ :set lossPct 100 }\\r\\n            }\\r\\n        }\\r\\n        :if (\\\$st = \\\"down\\\" && \\\$sent = 0 && \\\$lossPct = 0) do={\\r\\n            :set lossPct 100\\r\\n        }\\r\\n\\r\\n        :if (\\\$st != \\\"down\\\") do={\\r\\n            :set upCount (\\\$upCount + 1)\\r\\n        } else={\\r\\n            :if (\\\$lossPct < 100) do={\\r\\n                :set partialCount (\\\$partialCount + 1)\\r\\n            }\\r\\n        }\\r\\n\\r\\n        :set (\\\$ispMap->\\\$nIdx) \\\$isp\\r\\n        :set (\\\$stMap->\\\$nIdx) \\\$st\\r\\n        :set (\\\$lossMap->\\\$nIdx) \\\$lossPct\\r\\n        :set nIdx (\\\$nIdx + 1)\\r\\n    }\\r\\n\\r\\n    # --- Phase 2: Fail-Open / Last-Resort Route Synchronization ---\\r\\n    # Note: In RouterOS v7 /ip/route, newly added routes have unset `disabled`, so `find where disabled=no` returns empty!\\r\\n    # Always find by `comment=\\\$isp` and check `([/ip/route/get \\\$rId disabled] = true)` directly.\\r\\n    :local routeChanged false\\r\\n    :if (\\\$nIdx > 0) do={\\r\\n        :for j from=0 to=(\\\$nIdx - 1) do={\\r\\n            :local isp (\\\$ispMap->\\\$j)\\r\\n            :local st (\\\$stMap->\\\$j)\\r\\n            :local lossPct (\\\$lossMap->\\\$j)\\r\\n            :local shouldEnable false\\r\\n\\r\\n            :if (\\\$upCount > 0) do={\\r\\n                # Normal operation: at least 1 healthy WAN exists -> enable healthy WANs, disable down WANs\\r\\n                :if (\\\$st != \\\"down\\\") do={ :set shouldEnable true }\\r\\n            } else={\\r\\n                :if (\\\$partialCount > 0) do={\\r\\n                    # Fail-Open Last-Resort: all WANs exceeded threshold, keep degraded (<100% loss) WAN(s) alive!\\r\\n                    :if (\\\$lossPct < 100) do={ :set shouldEnable true }\\r\\n                } else={\\r\\n                    # Total blackout (all WANs at 100% loss): keep all routes enabled for instant 0ms recovery\\r\\n                    :set shouldEnable true\\r\\n                }\\r\\n            }\\r\\n\\r\\n            :local ispChanged false\\r\\n            :foreach rId in=[/ip/route/find where comment=\\\$isp] do={\\r\\n                :local isDis ([/ip/route/get \\\$rId disabled] = true)\\r\\n                :if (\\\$shouldEnable && \\\$isDis) do={\\r\\n                    /ip/route/enable \\\$rId\\r\\n                    :set routeChanged true\\r\\n                    :set ispChanged true\\r\\n                }\\r\\n                :if ((!\\\$shouldEnable) && (!\\\$isDis)) do={\\r\\n                    /ip/route/disable \\\$rId\\r\\n                    :set routeChanged true\\r\\n                    :set ispChanged true\\r\\n                }\\r\\n            }\\r\\n\\r\\n            :if (\\\$shouldEnable && \\\$ispChanged && \\\$st = \\\"down\\\" && \\\$upCount = 0 && \\\$partialCount > 0) do={\\r\\n                :log warning (\\\"Multi-WAN Last-Resort: keeping degraded \\\" . \\\$isp . \\\" (\\\" . \\\$lossPct . \\\"% loss) active because no healthier WAN is available\\\")\\r\\n            }\\r\\n        }\\r\\n    }\\r\\n\\r\\n    # Wait for kernel FIB to settle active routes\\r\\n    :if (\\\$routeChanged) do={\\r\\n        :delay 2s\\r\\n    } else={\\r\\n        :delay 1s\\r\\n    }\\r\\n\\r\\n    # --- Phase 3: Per-LAN Active Gateway Check & Targeted Conntrack Flush ---\\r\\n    :foreach rTab in=[/routing/table/find name~\\\"rtab-LAN\\\"] do={\\r\\n        :local tName [/routing/table/get \\\$rTab name]\\r\\n        :local prevGw [/routing/table/get \\\$rTab comment]\\r\\n        :local actRoute [/ip/route/find where routing-table=\\\$tName and dst-address=\\\"0.0.0.0/0\\\" and active=yes]\\r\\n        :local currentGw \\\"none\\\"\\r\\n        :local currentIsp \\\"NONE\\\"\\r\\n        :if ([:len \\\$actRoute] > 0) do={\\r\\n            :set currentGw [/ip/route/get (\\\$actRoute->0) gateway]\\r\\n            :set currentIsp [/ip/route/get (\\\$actRoute->0) comment]\\r\\n        }\\r\\n        :if (\\\$currentGw != \\\$prevGw) do={\\r\\n            :local lanName [:pick \\\$tName 5 [:len \\\$tName]]\\r\\n            :if ([:len \\\$prevGw] > 0) do={\\r\\n                :log warning (\\\"Multi-WAN Failover: \\\" . \\\$lanName . \\\" switched active gateway to \\\" . \\\$currentIsp . \\\" (\\\" . \\\$currentGw . \\\")\\\")\\r\\n            }\\r\\n            :local lanCidr \\\"\\\"\\r\\n            :foreach rlId in=[/routing/rule/find where table=\\\$tName] do={\\r\\n                :if (([/routing/rule/get \\\$rlId disabled] != true) && (\\\$lanCidr = \\\"\\\")) do={\\r\\n                    :set lanCidr [:tostr [/routing/rule/get \\\$rlId src-address]]\\r\\n                }\\r\\n            }\\r\\n            :if ([:len \\\$lanCidr] > 0) do={\\r\\n                :local slashPos [:find \\\$lanCidr \\\"/\\\"]\\r\\n                :local netStr [:pick \\\$lanCidr 0 \\\$slashPos]\\r\\n                :local maskNum [:tonum [:pick \\\$lanCidr (\\\$slashPos + 1) [:len \\\$lanCidr]]]\\r\\n                :local d1 [:find \\\$netStr \\\".\\\"]\\r\\n                :local d2 [:find \\\$netStr \\\".\\\" (\\\$d1 + 1)]\\r\\n                :local d3 [:find \\\$netStr \\\".\\\" (\\\$d2 + 1)]\\r\\n                :local oct1 [:pick \\\$netStr 0 \\\$d1]\\r\\n                :local oct2 [:pick \\\$netStr (\\\$d1 + 1) \\\$d2]\\r\\n                :local oct3 [:tonum [:pick \\\$netStr (\\\$d2 + 1) \\\$d3]]\\r\\n                :local count 1\\r\\n                :if (\\\$maskNum = 23) do={ :set count 2 }\\r\\n                :if (\\\$maskNum = 22) do={ :set count 4 }\\r\\n                :local oct3List [:tostr \\\$oct3]\\r\\n                :if (\\\$count > 1) do={\\r\\n                    :for k from=1 to=(\\\$count - 1) do={\\r\\n                        :set oct3List (\\\$oct3List . \\\"|\\\" . (\\\$oct3 + \\\$k))\\r\\n                    }\\r\\n                }\\r\\n                :local lanRx (\\\"^\\\" . \\\$oct1 . \\\"[.]\\\" . \\\$oct2 . \\\"[.](\\\" . \\\$oct3List . \\\")[.]\\\")\\r\\n                :do { /ip/firewall/connection/remove [find where (src-address~\\\$lanRx or dst-address~\\\$lanRx or reply-src-address~\\\$lanRx)] } on-error={}\\r\\n            }\\r\\n            /routing/table set \\\$rTab comment=\\\$currentGw\\r\\n        }\\r\\n    }\\r\\n}\"\r\
    \n# Note: Netwatch lacks RouterOS 'policy' permission to write :global Environment variables, so we update Environment via System Scheduler!\r\
    \n/system script add dont-require-permissions=no name=isp_status_update policy=read,write,policy,test source=\":local wanCnt \$wanCount\\r\\n:global IspStats\\r\\n:if ([:typeof \\\$IspStats] != \\\"array\\\") do={ :set IspStats [:toarray \\\"\\\"] }\\r\\n\\r\\n:local formatTime do={\\r\\n    :local raw \\\$1\\r\\n    :if ([:typeof \\\$raw] = \\\"nothing\\\" || [:len [:tostr \\\$raw]] = 0) do={ :return \\\"-\\\" }\\r\\n    :if ([:typeof \\\$raw] = \\\"num\\\") do={\\r\\n        :if (\\\$raw < 0 || \\\$raw > 10000000) do={ :return \\\"-\\\" }\\r\\n        :return ((\\\$raw / 1000) . \\\".\\\" . ((\\\$raw % 1000) / 100) . \\\"ms\\\")\\r\\n    }\\r\\n    :local s [:tostr \\\$raw]\\r\\n    :if (\\\$s ~ \\\"4294967\\\") do={ :return \\\"-\\\" }\\r\\n    :local msPos [:find \\\$s \\\"ms\\\"]\\r\\n    :if ([:typeof \\\$msPos] = \\\"num\\\") do={\\r\\n        :local usPos [:find \\\$s \\\"us\\\"]\\r\\n        :local msPart [:pick \\\$s 0 \\\$msPos]\\r\\n        :local tenth \\\"0\\\"\\r\\n        :if ([:typeof \\\$usPos] = \\\"num\\\" && \\\$usPos > (\\\$msPos + 2)) do={\\r\\n            :set tenth [:pick \\\$s (\\\$msPos + 2) (\\\$msPos + 3)]\\r\\n        }\\r\\n        :return (\\\$msPart . \\\".\\\" . \\\$tenth . \\\"ms\\\")\\r\\n    }\\r\\n    :local dotPos [:find \\\$s \\\".\\\"]\\r\\n    :if ([:typeof \\\$dotPos] = \\\"num\\\" && \\\$dotPos >= 6) do={\\r\\n        :local sec [:tonum [:pick \\\$s (\\\$dotPos - 2) \\\$dotPos]]\\r\\n        :local frac [:pick \\\$s (\\\$dotPos + 1) [:len \\\$s]]\\r\\n        :while ([:len \\\$frac] < 4) do={ :set frac (\\\$frac . \\\"0\\\") }\\r\\n        :local ms ((\\\$sec * 1000) + [:tonum [:pick \\\$frac 0 3]])\\r\\n        :local tenth [:pick \\\$frac 3 4]\\r\\n        :return (\\\$ms . \\\".\\\" . \\\$tenth . \\\"ms\\\")\\r\\n    }\\r\\n    :return \\\$s\\r\\n}\\r\\n\\r\\n# Pass 1: Collect metrics across all WANs to determine global Fail-Open state\\r\\n:local foundArr [:toarray \\\"\\\"]\\r\\n:local ispArr [:toarray \\\"\\\"]\\r\\n:local stArr [:toarray \\\"\\\"]\\r\\n:local sentArr [:toarray \\\"\\\"]\\r\\n:local lossCntArr [:toarray \\\"\\\"]\\r\\n:local lossPctArr [:toarray \\\"\\\"]\\r\\n:local rttArr [:toarray \\\"\\\"]\\r\\n:local jitArr [:toarray \\\"\\\"]\\r\\n:local upCount 0\\r\\n:local partialCount 0\\r\\n\\r\\n:for idx from=1 to=\\\$wanCnt do={\\r\\n    :local nwList [/tool netwatch find where (comment=(\\\"ISP\\\" . \\\$idx) or comment~(\\\"^ISP\\\" . \\\$idx . \\\"-\\\"))]\\r\\n    :if ([:len \\\$nwList] > 0) do={\\r\\n        :local nwId (\\\$nwList->0)\\r\\n        :local isp [/tool netwatch get \\\$nwId comment]\\r\\n        :local curStatus [:tostr [/tool netwatch get \\\$nwId status]]\\r\\n        :local sent 0\\r\\n        :local lossCnt 0\\r\\n        :local lossPct 0\\r\\n        :do { :set sent [:tonum [/tool netwatch get \\\$nwId sent-count]] } on-error={}\\r\\n        :do { :set lossCnt [:tonum [/tool netwatch get \\\$nwId loss-count]] } on-error={}\\r\\n        :if ([:typeof \\\$sent] != \\\"num\\\") do={ :set sent 0 }\\r\\n        :if ([:typeof \\\$lossCnt] != \\\"num\\\") do={ :set lossCnt 0 }\\r\\n\\r\\n        :if (\\\$sent > 0) do={\\r\\n            :set lossPct ((\\\$lossCnt * 100) / \\\$sent)\\r\\n        } else={\\r\\n            :local lpRaw \\\"\\\"\\r\\n            :do { :set lpRaw [:tostr [/tool netwatch get \\\$nwId loss-percent]] } on-error={}\\r\\n            :if ([:len \\\$lpRaw] > 0) do={\\r\\n                :local dPos [:find \\\$lpRaw \\\".\\\"]\\r\\n                :if ([:typeof \\\$dPos] = \\\"num\\\") do={\\r\\n                    :set lossPct [:tonum [:pick \\\$lpRaw 0 \\\$dPos]]\\r\\n                } else={\\r\\n                    :set lossPct [:tonum \\\$lpRaw]\\r\\n                }\\r\\n                :if ([:typeof \\\$lossPct] != \\\"num\\\") do={ :set lossPct 0 }\\r\\n            }\\r\\n        }\\r\\n        :if (\\\$curStatus = \\\"down\\\" && \\\$sent = 0 && \\\$lossPct = 0) do={\\r\\n            :set lossPct 100\\r\\n        }\\r\\n\\r\\n        :if (\\\$curStatus != \\\"down\\\") do={\\r\\n            :set upCount (\\\$upCount + 1)\\r\\n        } else={\\r\\n            :if (\\\$lossPct < 100) do={\\r\\n                :set partialCount (\\\$partialCount + 1)\\r\\n            }\\r\\n        }\\r\\n\\r\\n        :local rttRaw \\\"\\\"\\r\\n        :local jitRaw \\\"\\\"\\r\\n        :do { :set rttRaw [/tool netwatch get \\\$nwId rtt-avg] } on-error={}\\r\\n        :do { :set jitRaw [/tool netwatch get \\\$nwId rtt-jitter] } on-error={}\\r\\n\\r\\n        :set (\\\$foundArr->\\\$idx) true\\r\\n        :set (\\\$ispArr->\\\$idx) \\\$isp\\r\\n        :set (\\\$stArr->\\\$idx) \\\$curStatus\\r\\n        :set (\\\$sentArr->\\\$idx) \\\$sent\\r\\n        :set (\\\$lossCntArr->\\\$idx) \\\$lossCnt\\r\\n        :set (\\\$lossPctArr->\\\$idx) \\\$lossPct\\r\\n        :set (\\\$rttArr->\\\$idx) \\\$rttRaw\\r\\n        :set (\\\$jitArr->\\\$idx) \\\$jitRaw\\r\\n    } else={\\r\\n        :set (\\\$foundArr->\\\$idx) false\\r\\n    }\\r\\n}\\r\\n\\r\\n# Pass 2: Update RAM Dashboard variables, log packet loss & verify route synchronization\\r\\n:local needRouteSync false\\r\\n\\r\\n:for idx from=1 to=\\\$wanCnt do={\\r\\n    :if ((\\\$foundArr->\\\$idx) = true) do={\\r\\n        :local isp (\\\$ispArr->\\\$idx)\\r\\n        :local curStatus (\\\$stArr->\\\$idx)\\r\\n        :local sent (\\\$sentArr->\\\$idx)\\r\\n        :local lossCnt (\\\$lossCntArr->\\\$idx)\\r\\n        :local lossPct (\\\$lossPctArr->\\\$idx)\\r\\n\\r\\n        :local shouldEnable false\\r\\n        :if (\\\$upCount > 0) do={\\r\\n            :if (\\\$curStatus != \\\"down\\\") do={ :set shouldEnable true }\\r\\n        } else={\\r\\n            :if (\\\$partialCount > 0) do={\\r\\n                :if (\\\$lossPct < 100) do={ :set shouldEnable true }\\r\\n            } else={\\r\\n                :set shouldEnable true\\r\\n            }\\r\\n        }\\r\\n\\r\\n        :foreach rId in=[/ip route find where comment=\\\$isp] do={\\r\\n            :local isDis ([/ip route get \\\$rId disabled] = true)\\r\\n            :if (\\\$shouldEnable && \\\$isDis) do={\\r\\n                :set needRouteSync true\\r\\n            }\\r\\n            :if ((!\\\$shouldEnable) && (!\\\$isDis)) do={\\r\\n                :set needRouteSync true\\r\\n            }\\r\\n        }\\r\\n\\r\\n        :if (\\\$sent = 0 && \\\$curStatus != \\\"down\\\") do={\\r\\n            :local initMsg (\\\"[\\\" . \\\$isp . \\\"] PROBING (waiting for first 10s window)...\\\")\\r\\n            :if (\\\$idx = 1) do={ :global \\\"WAN1_Status\\\" \\\$initMsg }\\r\\n            :if (\\\$idx = 2) do={ :global \\\"WAN2_Status\\\" \\\$initMsg }\\r\\n            :if (\\\$idx = 3) do={ :global \\\"WAN3_Status\\\" \\\$initMsg }\\r\\n            :if (\\\$idx = 4) do={ :global \\\"WAN4_Status\\\" \\\$initMsg }\\r\\n        } else={\\r\\n            :local rttStr \\\"timeout\\\"\\r\\n            :local jitStr \\\"-\\\"\\r\\n            :if (\\\$lossPct < 100) do={\\r\\n                :set rttStr [\\\$formatTime (\\\$rttArr->\\\$idx)]\\r\\n                :if (\\\$rttStr = \\\"-\\\") do={ :set rttStr \\\"timeout\\\" }\\r\\n                :set jitStr [\\\$formatTime (\\\$jitArr->\\\$idx)]\\r\\n            }\\r\\n\\r\\n            :local stateTag \\\"ONLINE\\\"\\r\\n            :if (\\\$curStatus = \\\"down\\\") do={\\r\\n                :if (\\\$upCount = 0 && \\\$partialCount > 0 && \\\$lossPct < 100) do={\\r\\n                    :set stateTag \\\"LAST-RESORT\\\"\\r\\n                } else={\\r\\n                    :set stateTag \\\"DOWN\\\"\\r\\n                }\\r\\n            } else={\\r\\n                :if (\\\$lossPct > 0) do={\\r\\n                    :set stateTag \\\"DEGRADED\\\"\\r\\n                }\\r\\n            }\\r\\n\\r\\n            :local evKey (\\\"ev\\\" . \\\$idx)\\r\\n            :local maxKey (\\\"max\\\" . \\\$idx)\\r\\n            :local prevKey (\\\"prev\\\" . \\\$idx)\\r\\n            :local evCnt [:tonum (\\\$IspStats->\\\$evKey)]\\r\\n            :if ([:typeof \\\$evCnt] != \\\"num\\\") do={ :set evCnt 0 }\\r\\n            :local maxLoss [:tonum (\\\$IspStats->\\\$maxKey)]\\r\\n            :if ([:typeof \\\$maxLoss] != \\\"num\\\") do={ :set maxLoss 0 }\\r\\n            :local prevLoss [:tonum (\\\$IspStats->\\\$prevKey)]\\r\\n            :if ([:typeof \\\$prevLoss] != \\\"num\\\") do={ :set prevLoss 0 }\\r\\n\\r\\n            :if (\\\$lossPct > 0) do={\\r\\n                :set evCnt (\\\$evCnt + 1)\\r\\n                :if (\\\$lossPct > \\\$maxLoss) do={ :set maxLoss \\\$lossPct }\\r\\n                :if (\\\$lossPct >= 10 && \\\$lossPct != \\\$prevLoss) do={\\r\\n                    :log warning (\\\"ISP Monitor [\\\" . \\\$isp . \\\"]: packet loss \\\" . \\\$lossPct . \\\"% (\\\" . \\\$lossCnt . \\\"/\\\" . \\\$sent . \\\"), avg RTT: \\\" . \\\$rttStr . \\\", status: \\\" . \\\$stateTag)\\r\\n                }\\r\\n            } else={\\r\\n                :if (\\\$prevLoss >= 10) do={\\r\\n                    :log info (\\\"ISP Monitor [\\\" . \\\$isp . \\\"]: packet loss cleared (0%), avg RTT: \\\" . \\\$rttStr)\\r\\n                }\\r\\n            }\\r\\n\\r\\n            :set (\\\$IspStats->\\\$evKey) \\\$evCnt\\r\\n            :set (\\\$IspStats->\\\$maxKey) \\\$maxLoss\\r\\n            :set (\\\$IspStats->\\\$prevKey) \\\$lossPct\\r\\n\\r\\n            :local summary (\\\"[\\\" . \\\$isp . \\\"] \\\" . \\\$stateTag . \\\" | Loss: \\\" . \\\$lossPct . \\\"% (\\\" . \\\$lossCnt . \\\"/\\\" . \\\$sent . \\\") | RTT: \\\" . \\\$rttStr . \\\" | Jitter: \\\" . \\\$jitStr . \\\" | LossEvents: \\\" . \\\$evCnt . \\\" (Max: \\\" . \\\$maxLoss . \\\"%)\\\")\\r\\n            :if (\\\$idx = 1) do={ :global \\\"WAN1_Status\\\" \\\$summary }\\r\\n            :if (\\\$idx = 2) do={ :global \\\"WAN2_Status\\\" \\\$summary }\\r\\n            :if (\\\$idx = 3) do={ :global \\\"WAN3_Status\\\" \\\$summary }\\r\\n            :if (\\\$idx = 4) do={ :global \\\"WAN4_Status\\\" \\\$summary }\\r\\n        }\\r\\n    }\\r\\n}\\r\\n\\r\\n# Watchdog: trigger clear_conn if route state needs synchronization\\r\\n:if (\\\$needRouteSync) do={\\r\\n    /system script run clear_conn\\r\\n}\"\r\
    \n\r\
    \n:put \"[9/11] Netwatch (pfSense-style Continuous Loss/RTT Probe) & Dashboard Scheduler...\"\r\
    \n:global IspStats [:toarray \"\"]\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local host (\$checkHosts->(\$i - 1))\r\
    \n    :local ispLabel (\$UserConfig->(\"wan\" . \$i . \"_label\"))\r\
    \n    :local stDelay ((4 + (\$i * 2)) . \"s\")\r\
    \n    :if (\$i = 1) do={ :global \"WAN1_Status\" (\"[\" . \$ispLabel . \"] INITIALIZING...\") }\r\
    \n    :if (\$i = 2) do={ :global \"WAN2_Status\" (\"[\" . \$ispLabel . \"] INITIALIZING...\") }\r\
    \n    :if (\$i = 3) do={ :global \"WAN3_Status\" (\"[\" . \$ispLabel . \"] INITIALIZING...\") }\r\
    \n    :if (\$i = 4) do={ :global \"WAN4_Status\" (\"[\" . \$ispLabel . \"] INITIALIZING...\") }\r\
    \n\r\
    \n    # 20 probes x 450ms + 1s timeout = 9.55s <= 10s interval (5% loss resolution, zero packet-train warning!).\r\
    \n    # clear_conn manages route enable/disable centrally with Fail-Open / Last-Resort protection!\r\
    \n    /tool netwatch add comment=\$ispLabel host=\$host type=icmp \\\r\
    \n        interval=10s startup-delay=\$stDelay packet-count=20 packet-interval=450ms timeout=1s \\\r\
    \n        thr-loss-percent=30% thr-avg=500ms thr-max=2s thr-jitter=2s thr-stdev=1s \\\r\
    \n        down-script=\"/system script run clear_conn;\" \\\r\
    \n        up-script=\"/system script run clear_conn;\"\r\
    \n}\r\
    \n\r\
    \n# Scheduler runs with 'policy' privilege so it CAN update global variables in Winbox -> Scripts -> Environment every 10s\r\
    \n/system scheduler add name=\"isp_status_dashboard\" interval=10s start-time=startup policy=read,write,policy,test \\\r\
    \n    comment=\"Updates live WAN1_Status..WAN4_Status in Environment (RAM only) + Fail-Open route watchdog\" \\\r\
    \n    on-event=\"/system script run isp_status_update\"\r\
    \n\r\
    \n:put \"[10/11] LED Status Monitor & System Clock/NTP...\"\r\
    \n:do {\r\
    \n    :if ([:len [/system leds find where leds~\"user-led\"]] = 0) do={\r\
    \n        /system leds add leds=user-led type=on disabled=no\r\
    \n    } else={\r\
    \n        :local existingLed ([/system leds find where leds~\"user-led\"]->0)\r\
    \n        /system leds set \$existingLed type=on disabled=no\r\
    \n    }\r\
    \n} on-error={}\r\
    \n\r\
    \n:if ([:len [/system leds find where leds~\"user-led\"]] > 0) do={\r\
    \n    /system scheduler add name=\"isp_led_monitor\" interval=10s start-time=startup comment=(\"Visual status monitor for \" . \$wanCount . \" WANs\") \\\r\
    \n        on-event=\":local wanCnt \$wanCount\\r\\n:local ledList [/system leds find where leds~\\\"user-led\\\"]\\r\\n:if ([:len \\\$ledList] > 0) do={\\r\\n    :local ledId (\\\$ledList->0)\\r\\n    :local anyDown false\\r\\n    :local isDown [:toarray \\\"\\\"]\\r\\n    :for w from=1 to=\\\$wanCnt do={\\r\\n        :local nw [/tool netwatch find where (comment=(\\\"ISP\\\" . \\\$w) or comment~(\\\"^ISP\\\" . \\\$w . \\\"-\\\"))]\\r\\n        :if ([:len \\\$nw] > 0) do={\\r\\n            :if ([/tool netwatch get (\\\$nw->0) status] = \\\"down\\\") do={\\r\\n                :set (\\\$isDown->(\\\"w\\\" . \\\$w)) true\\r\\n                :set anyDown true\\r\\n            } else={\\r\\n                :set (\\\$isDown->(\\\"w\\\" . \\\$w)) false\\r\\n            }\\r\\n        }\\r\\n    }\\r\\n    :if (!\\\$anyDown) do={\\r\\n        :if ([/system leds get \\\$ledId type] != \\\"on\\\") do={\\r\\n            /system leds set \\\$ledId type=on\\r\\n        }\\r\\n    } else={\\r\\n        # Set type=off ONLY ONCE on transition (zero recurring config changes, zero log spam, zero flash wear!)\\r\\n        :if ([/system leds get \\\$ledId type] != \\\"off\\\") do={\\r\\n            /system leds set \\\$ledId type=off\\r\\n        }\\r\\n        :delay 300ms\\r\\n        :for w from=1 to=\\\$wanCnt do={\\r\\n            :if ((\\\$isDown->(\\\"w\\\" . \\\$w)) = true) do={\\r\\n                :for b from=1 to=\\\$w do={\\r\\n                    /blink duration=250ms\\r\\n                    :delay 350ms\\r\\n                }\\r\\n                :if (\\\$w < \\\$wanCnt) do={\\r\\n                    :delay 700ms\\r\\n                }\\r\\n            }\\r\\n        }\\r\\n    }\\r\\n}\"\r\
    \n    :put \"   -> 'user-led' detected! Scheduler 'isp_led_monitor' (every 10s) created for \$wanCount WAN(s).\"\r\
    \n} else={\r\
    \n    :put \"   -> No 'user-led' found on this MikroTik model. Skipping LED monitor.\"\r\
    \n}\r\
    \n\r\
    \n/system clock set time-zone-name=Europe/Kyiv\r\
    \n\r\
    \n/system ntp client set enabled=yes\r\
    \n:do {\r\
    \n    /system ntp client servers add address=162.159.200.1\r\
    \n    /system ntp client servers add address=109.110.82.19\r\
    \n} on-error={}\r\
    \n\r\
    \n:do {/ip neighbor discovery-settings set discover-interface-list=!WAN} on-error={}\r\
    \n\r\
    \n:put \"[11/11] Assigning Ethernet Ports to LAN Bridges & Finalizing Account Security...\"\r\
    \n:for p from=1 to=24 do={\r\
    \n    :local pName (\"ether\" . \$p)\r\
    \n    :local targetLan (\$UserConfig->(\"port_\" . \$pName))\r\
    \n    :if ([:typeof \$targetLan] = \"num\" && \$targetLan >= 1 && \$targetLan <= \$lanCount) do={\r\
    \n        :if ([:len [/interface find where name=\$pName]] > 0) do={\r\
    \n            /interface bridge port add bridge=(\"bridge-LAN\" . \$targetLan) interface=\$pName comment=(\"LAN\" . \$targetLan)\r\
    \n            :if ([/interface get [find name=\$pName] comment] = \"\") do={\r\
    \n                /interface set [find name=\$pName] comment=(\"LAN\" . \$targetLan)\r\
    \n            }\r\
    \n        }\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n# Remove default 'admin' account ONLY after verifying the new 'full' administrator is active\r\
    \n:if (\$adminMode = \"replace_admin\") do={\r\
    \n    :if ([:len [/user find where name=\$adminUser and group=\"full\" and !disabled]] > 0) do={\r\
    \n        :do { /user remove [find name=\"admin\"] } on-error={}\r\
    \n        :put \"   -> Default 'admin' user removed. Active administrator: '\$adminUser'\"\r\
    \n    }\r\
    \n}\r\
    \n:if (\$adminMode = \"update_user\") do={\r\
    \n    :put \"   -> Password updated for administrator: '\$adminUser'\"\r\
    \n}\r\
    \n\r\
    \n# Clear global configuration array from RAM so PPPoE/config data does not remain in Environment\r\
    \n:set UserConfig [:toarray \"\"]\r\
    \n:do { /system script environment remove [find name=\"UserConfig\"] } on-error={}\r\
    \n\r\
    \n:put \"\\n--- Configuration Applied Successfully ---\"\r\
    \n:if (\$adminMode != \"skip\") do={\r\
    \n    :put (\"\\nIMPORTANT: Use login '\" . \$adminUser . \"' with your new password for your next Winbox/SSH connection.\")\r\
    \n}\r\
    \n:put \"Live ISP Status Dashboard: Open Winbox -> System -> Scripts -> Environment (WAN1_Status, WAN2_Status...).\"\r\
    \n:put \"Add any Wi-Fi or SFP interfaces to the appropriate LAN bridges in Bridge -> Ports if needed.\"\r\
    \n:put \"For any questions or suggestions, please contact me on Signal: yurapolskoy.01\"\r\
    \n:put \"\\nEnjoy!\\n\"\r\
    \n:put \"*** GLORY TO UKRAINE! ***\"\r\
    \n\r\
    \n# Remove temporary L2 MAC-Winbox setup rule on WAN ports as the very last operation\r\
    \n:do { /ip firewall filter remove [find comment=\"TEMP_MAC_WINBOX_SETUP\"] } on-error={}"
