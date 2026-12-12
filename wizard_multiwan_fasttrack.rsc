# Multi-WAN/Multi-LAN Failover Wizard for RouterOS v7 (FastTrack + Routing Rules Edition)
# By Yurii Polskoi & Gemini

# 1. Check your router's firmware version; it must be 7.19 or higher
# 2. Reset the MikroTik with no default configuration. Use Winbox: System -> Reset configuration -> No default configuration -> Reset configuration. Or use terminal: /system/reset-configuration no-defaults=yes
# 3. Upload this file to the MikroTik.
# 4. Open new terminal in Winbox.
# 5. Input the command: /import file-name=wizard_multiwan_fasttrack.rsc
# 6. Run the script: /system/script/run script-setup
# 7. Follow the instructions.
# 8. After the script has finished running, add the necessary interfaces to the appropriate LAN bridges.

#----------------------------------------------------------------

# 1. Перевірте версію прошивки роутера, вона має бути 7.19 або вище.
# 2. Видаліть із MikroTik усі налаштування через Winbox: System -> Reset configuration -> No default configuration -> Reset configuration, або через термінал: /system/reset-configuration no-defaults=yes
# 3. Завантажте цей файл на MikroTik.
# 4. Відкрийте термінал (New terminal) в Winbox.
# 5. Введіть команду: /import file-name=wizard_multiwan_fasttrack.rsc
# 6. Запустіть скрипт командою: /system/script/run script-setup
# 7. Слідуйте інструкціям.
# 8. По завершенню роботи скрипта додайте потрібні інтерфейси в відповідні бріджі LAN.

# По всім питанням щодо роботи скрипта конфігурації звертайтеся в Signal: yurapolskoy.01
# !!!СЛАВА УКРАЇНІ!!!

/system script add dont-require-permissions=no name=script-setup owner=admin policy=ftp,reboot,read,write,policy,test,password,sniff,sensitive,romon source="# --- Multi-WAN/Multi-LAN Failover Wizard for RouterOS v7 (FastTrack + Routing Rules) ---\r\
    \n# Updated: Zero-Mangle RPDB Routing Rules, Universal FastTrack (v7.21+ L3HW compatible) & Dynamic ISP LED Monitor\r\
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
    \n:put \"\\nATTENTION!!! This script will clear all current settings! Continue (yes/no)\"\r\
    \n:if ([/terminal ask] != \"yes\") do={\r\
    \n    :error \"Exiting from script\"\r\
    \n}\r\
    \n\r\
    \n# --- CLEANUP ---\r\
    \n:put \"\\n[1/9] Cleaning up...\"\r\
    \n:do {/system scheduler remove [find name=\"isp_led_monitor\"]} on-error={}\r\
    \n:do {/system scheduler remove [find name=\"initial_routes\"]} on-error={}\r\
    \n:do {/system leds remove [find where leds~\"user-led\"]} on-error={}\r\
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
    \n:do {/tool netwatch remove [find]} on-error={}\r\
    \n:do {/system script remove [find name=\"clear_conn\"]} on-error={}\r\
    \n:do {/interface vlan remove [find where !dynamic]} on-error={}\r\
    \n:do {/interface list member remove [find where !dynamic]} on-error={}\r\
    \n:do {/interface list remove [find where !builtin]} on-error={}\r\
    \n:do {/interface pppoe-client remove [find]} on-error={}\r\
    \n:do {/interface ppp-client remove [find]} on-error={}\r\
    \n:do {/interface pptp-client remove [find]} on-error={}\r\
    \n:do {/interface l2tp-client remove [find]} on-error={}\r\
    \n\r\
    \n# Rename interfaces to default names\r\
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
    \n# --- DATA COLLECTION ---\r\
    \n:put \"\\n---------- WAN configuration ----------\"\r\
    \n\r\
    \n:local wanCount 0\r\
    \n:while (\$wanCount < 2 || \$wanCount > 4) do={\r\
    \n    :put \"\\nEnter the number of WAN interfaces (2-4):\"\r\
    \n    :set wanCount [:tonum [/terminal ask]]\r\
    \n}\r\
    \n\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local wanName (\"WAN\" . \$i)\r\
    \n    :put \"\\n--- Settings for \$wanName ---\"\r\
    \n    :local physInt \"\"\r\
    \n    :local validInt false\r\
    \n    :while (\$validInt = false) do={\r\
    \n        :put \"Enter physical interface (e.g., ether1, sfp1):\"\r\
    \n        :set physInt [/terminal ask]\r\
    \n        :if ([:len [/interface find name=\$physInt]] > 0) do={ :set validInt true } else={ :put \"Error: Interface does not exist!\" }\r\
    \n    }\r\
    \n    :put \"\\nUse VLAN for \$wanName\? (yes/no):\"\r\
    \n    :local isVlan [/terminal ask]\r\
    \n    :local vlanId 0\r\
    \n    :if (\$isVlan = \"yes\") do={\r\
    \n        :while (\$vlanId < 2 || \$vlanId > 4094) do={\r\
    \n            :put \"Enter VLAN ID (2-4094):\"\r\
    \n            :set vlanId [:tonum [/terminal ask]]\r\
    \n        }\r\
    \n    }\r\
    \n    :local wanType \"\"\r\
    \n    :while (\$wanType != \"dhcp\" && \$wanType != \"static\" && \$wanType != \"pppoe\") do={\r\
    \n        :put \"\\nConnection type (dhcp/static/pppoe):\"\r\
    \n        :set wanType [/terminal ask]\r\
    \n        :if (\$wanType != \"dhcp\" && \$wanType != \"static\" && \$wanType != \"pppoe\") do={\r\
    \n            :put \"Error: Connection type must be dhcp, static, or pppoe!\"\r\
    \n        }\r\
    \n    }\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_phys\")) \$physInt\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_type\")) \$wanType\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_vlan\")) \$isVlan\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_vlanid\")) \$vlanId\r\
    \n    :if (\$wanType = \"static\") do={\r\
    \n        :put \"Enter IP/Mask for \$wanName (e.g., 1.2.3.4/24):\"\r\
    \n        :set (\$UserConfig->(\"wan\" . \$i . \"_ip\")) [/terminal ask]\r\
    \n        :put \"Enter Gateway IP for \$wanName:\"\r\
    \n        :set (\$UserConfig->(\"wan\" . \$i . \"_gw\")) [/terminal ask]\r\
    \n    }\r\
    \n    :if (\$wanType = \"pppoe\") do={\r\
    \n        :put \"PPPoE Username:\"\r\
    \n        :set (\$UserConfig->(\"wan\" . \$i . \"_user\")) [/terminal ask]\r\
    \n        :put \"PPPoE Password:\"\r\
    \n        :set (\$UserConfig->(\"wan\" . \$i . \"_pass\")) [/terminal ask]\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n:put \"\\n---------- LAN configuration ----------\"\r\
    \n\r\
    \n:local lanCount 0\r\
    \n:while (\$lanCount < 1 || \$lanCount > 4) do={\r\
    \n    :put \"\\nEnter the number of LAN networks (1-4):\"\r\
    \n    :set lanCount [:tonum [/terminal ask]]\r\
    \n}\r\
    \n\r\
    \n:for i from=1 to=\$lanCount do={\r\
    \n    :put \"\\n--- Settings for LAN\$i ---\"\r\
    \n\r\
    \n    # 1. Ask for subnet mask first\r\
    \n    :local lanMask 0\r\
    \n    :while (\$lanMask != 24 && \$lanMask != 23 && \$lanMask != 22) do={\r\
    \n        :put \"Select subnet mask (24, 23 or 22):\"\r\
    \n        :set lanMask [:tonum [/terminal ask]]\r\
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
    \n            :put \"Enter WAN number (1-\$wanCount) for Priority \$p:\"\r\
    \n            :set pWan [:tonum [/terminal ask]]\r\
    \n            :if (\$pWan < 1 || \$pWan > \$wanCount) do={\r\
    \n                :put \"Error: Enter a number between 1 and \$wanCount!\"\r\
    \n            } else={\r\
    \n                :if ((\$usedWans->(\"wan\" . \$pWan)) = true) do={\r\
    \n                    :put \"Error: WAN\$pWan is already assigned to a higher priority for LAN\$i!\"\r\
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
    \n:put \"\\n--- Data collection finished. Starting Construction Phase ---\\n\"\r\
    \n\r\
    \n# --- CONSTRUCTION ---\r\
    \n:put \"[2/9] Creating Interface Lists and Bridges...\"\r\
    \n/interface list add name=WAN\r\
    \n/interface list add name=LAN\r\
    \n:for i from=1 to=\$lanCount do={\r\
    \n    /interface bridge add name=(\"bridge-LAN\" . \$i)\r\
    \n    /interface list member add interface=(\"bridge-LAN\" . \$i) list=LAN\r\
    \n    /ip address add address=((\$UserConfig->(\"lan\" . \$i . \"_ip\")) . \"/\" . (\$UserConfig->(\"lan\" . \$i . \"_mask\"))) interface=(\"bridge-LAN\" . \$i)\r\
    \n    /routing table add name=(\"rtab-LAN\" . \$i) fib\r\
    \n}\r\
    \n\r\
    \n:put \"[3/9] Configuring WAN Interfaces and Renaming...\"\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local basePhys (\$UserConfig->(\"wan\" . \$i . \"_phys\"))\r\
    \n    :local currentPhys \"\"\r\
    \n\r\
    \n    # Determine the current port name (if it has already been renamed)\r\
    \n    :if ([:len [/interface find name=\$basePhys]] > 0) do={\r\
    \n        :set currentPhys \$basePhys\r\
    \n    } else={\r\
    \n        :set currentPhys [/interface get [find name~(\"^\" . \$basePhys . \"-WAN\")] name]\r\
    \n    }\r\
    \n\r\
    \n    :local finalInt \"\"\r\
    \n    :local ispName (\"ISP\" . \$i)\r\
    \n\r\
    \n    :if ((\$UserConfig->(\"wan\" . \$i . \"_vlan\")) = \"yes\") do={\r\
    \n        :local vId (\$UserConfig->(\"wan\" . \$i . \"_vlanid\"))\r\
    \n        :set finalInt (\"vlan\" . \$vId . \"-WAN\" . \$i)\r\
    \n        /interface vlan add name=\$finalInt vlan-id=\$vId interface=\$currentPhys comment=\$ispName\r\
    \n    } else={\r\
    \n        # We rename it only if it's a 'clean' port\r\
    \n        :if (\$currentPhys = \$basePhys) do={\r\
    \n            :set finalInt (\$basePhys . \"-WAN\" . \$i)\r\
    \n            /interface set [find name=\$currentPhys] name=\$finalInt comment=\$ispName\r\
    \n        } else={\r\
    \n            :set finalInt \$currentPhys\r\
    \n        }\r\
    \n    }\r\
    \n\r\
    \n    :local wType (\$UserConfig->(\"wan\" . \$i . \"_type\"))\r\
    \n    :local gatewayVal \$finalInt\r\
    \n    :local listMemberInt \$finalInt\r\
    \n\r\
    \n    :if (\$wType = \"dhcp\") do={\r\
    \n        /ip dhcp-client add interface=\$finalInt add-default-route=no use-peer-dns=no use-peer-ntp=no disabled=no comment=\$ispName \\\r\
    \n            script=\":local isp \$ispName;\\r\\n:local runGateway [/ip route get [find comment=(\\\$isp . \\\"-check\\\")] gateway];\\r\\n:local newGateway (\\\$\\\"gateway-address\\\" . \\\"%\\\" . \\\$\\\"interface\\\");\\r\\n:if (\\\$newGateway != \\\$runGateway) do={\\r\\n    /ip route set [find comment=\\\$isp] gateway=\\\$newGateway;\\r\\n    /ip route set [find comment=(\\\$isp . \\\"-check\\\")] gateway=\\\$newGateway;\\r\\n}\"\r\
    \n    }\r\
    \n    :if (\$wType = \"static\") do={\r\
    \n        /ip address add address=(\$UserConfig->(\"wan\" . \$i . \"_ip\")) interface=\$finalInt comment=\$ispName\r\
    \n        :set gatewayVal (\$UserConfig->(\"wan\" . \$i . \"_gw\"))\r\
    \n    }\r\
    \n    :if (\$wType = \"pppoe\") do={\r\
    \n        :local pppoeName (\"pppoe-WAN\" . \$i)\r\
    \n        /interface pppoe-client add name=\$pppoeName interface=\$finalInt user=(\$UserConfig->(\"wan\" . \$i . \"_user\")) password=(\$UserConfig->(\"wan\" . \$i . \"_pass\")) add-default-route=no disabled=no comment=\$ispName\r\
    \n        :set gatewayVal \$pppoeName\r\
    \n        :set listMemberInt \$pppoeName\r\
    \n    }\r\
    \n\r\
    \n    :set (\$UserConfig->(\"wan\" . \$i . \"_active_gw\")) \$gatewayVal\r\
    \n    /interface list member add interface=\$listMemberInt list=WAN\r\
    \n}\r\
    \n\r\
    \n:put \"[4/9] Initializing Routing & RPDB Routing Rules...\"\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local ispName (\"ISP\" . \$i)\r\
    \n    :local gw (\$UserConfig->(\"wan\" . \$i . \"_active_gw\"))\r\
    \n    /routing table add name=(\"rtab-ISP\" . \$i) fib\r\
    \n    /ip route add comment=\$ispName distance=(\$i * 10) dst-address=0.0.0.0/0 gateway=\$gw routing-table=main\r\
    \n    /ip route add comment=(\$ispName . \"-check\") distance=1 dst-address=0.0.0.0/0 gateway=\$gw routing-table=(\"rtab-ISP\" . \$i)\r\
    \n}\r\
    \n\r\
    \n:for l from=1 to=\$lanCount do={\r\
    \n    :for p from=1 to=\$wanCount do={\r\
    \n        :local pWan (\$UserConfig->(\"lan\" . \$l . \"_prio\" . \$p))\r\
    \n        :local dist (\$p * 10)\r\
    \n        :local gw (\$UserConfig->(\"wan\" . \$pWan . \"_active_gw\"))\r\
    \n        /ip route add comment=(\"ISP\" . \$pWan) distance=\$dist dst-address=0.0.0.0/0 gateway=\$gw routing-table=(\"rtab-LAN\" . \$l)\r\
    \n    }\r\
    \n}\r\
    \n\r\
    \n# 1. Netwatch check hosts MUST always go via their dedicated ISP table (highest RPDB priority)\r\
    \n:local checkHosts {\"9.9.9.9\"; \"1.1.1.1\"; \"8.8.4.4\"; \"208.67.222.222\"}\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local host (\$checkHosts->(\$i-1))\r\
    \n    /routing rule add action=lookup-only-in-table dst-address=(\$host . \"/32\") table=(\"rtab-ISP\" . \$i) comment=(\"Force Netwatch host via ISP\" . \$i)\r\
    \n}\r\
    \n\r\
    \n# 2. Local & Inter-LAN destinations stay in 'main' table (enables router access & optional shared devices)\r\
    \n:for l from=1 to=\$lanCount do={\r\
    \n    :local cidr (\$UserConfig->(\"lan\" . \$l . \"_cidr\"))\r\
    \n    /routing rule add action=lookup-only-in-table dst-address=\$cidr table=main comment=(\"Keep destination LAN\" . \$l . \" in main table\")\r\
    \n}\r\
    \n\r\
    \n# 3. Policy Based Routing per LAN subnet (100% FastTrack compatible, replaces Mangle)\r\
    \n:for l from=1 to=\$lanCount do={\r\
    \n    :local cidr (\$UserConfig->(\"lan\" . \$l . \"_cidr\"))\r\
    \n    /routing rule add action=lookup src-address=\$cidr table=(\"rtab-LAN\" . \$l) comment=(\"Policy route for LAN\" . \$l)\r\
    \n}\r\
    \n\r\
    \n:put \"[5/9] Configuring DHCP Servers for LANs...\"\r\
    \n/ip dns set allow-remote-requests=yes servers=8.8.8.8,1.1.1.1\r\
    \n\r\
    \n:for i from=1 to=\$lanCount do={\r\
    \n    :local lanIp (\$UserConfig->(\"lan\" . \$i . \"_ip\"))\r\
    \n    :local networkAddr (\$UserConfig->(\"lan\" . \$i . \"_cidr\"))\r\
    \n    :local poolRange (\$UserConfig->(\"lan\" . \$i . \"_pool\"))\r\
    \n    :local bridgeName (\"bridge-LAN\" . \$i)\r\
    \n    :local poolName (\"pool-LAN\" . \$i)\r\
    \n\r\
    \n    :put \"   -> Creating DHCP for \$bridgeName (Subnet: \$networkAddr, Range: \$poolRange)\"\r\
    \n\r\
    \n    /ip pool add name=\$poolName ranges=\$poolRange\r\
    \n    /ip dhcp-server add address-pool=\$poolName interface=\$bridgeName name=(\"dhcp-LAN\" . \$i) disabled=no\r\
    \n    /ip dhcp-server network add address=\$networkAddr gateway=\$lanIp dns-server=\$lanIp comment=(\"Network for LAN\" . \$i)\r\
    \n}\r\
    \n\r\
    \n:put \"[6/9] Firewall (with FastTrack) & NAT...\"\r\
    \n:for i from=1 to=\$lanCount do={\r\
    \n    /ip firewall address-list add address=(\$UserConfig->(\"lan\" . \$i . \"_cidr\")) list=lan_subnets comment=(\"Subnet LAN\" . \$i)\r\
    \n}\r\
    \n\r\
    \n/ip firewall filter add action=accept chain=input comment=\"ping allow\" in-interface-list=WAN protocol=icmp\r\
    \n/ip firewall filter add action=accept chain=input comment=\"established, related, untracked\" connection-state=established,related,untracked\r\
    \n/ip firewall filter add action=drop chain=input comment=\"invalid\" connection-state=invalid\r\
    \n/ip firewall filter add action=drop chain=input comment=\"ALL from WAN\" in-interface-list=WAN\r\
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
    \n:put \"[7/9] Scripts...\"\r\
    \n/system script add dont-require-permissions=yes name=clear_conn source=\":delay 2s;\\r\\n:foreach rTab in=[/routing/table/find name~\\\"rtab-LAN\\\"] do={\\r\\n    :local tName [/routing/table/get \\\$rTab name];\\r\\n    :local prevGw [/routing/table/get \\\$rTab comment];\\r\\n    :local actRoute [/ip/route/find routing-table=\\\$tName dst-address=\\\"0.0.0.0/0\\\" active=yes];\\r\\n    :local currentGw \\\"none\\\";\\r\\n    :if ([:len \\\$actRoute] > 0) do={\\r\\n        :set currentGw [/ip/route/get (\\\$actRoute->0) gateway];\\r\\n    };\\r\\n    :if (\\\$currentGw != \\\$prevGw) do={\\r\\n        :local lanRule [/routing/rule/find table=\\\$tName disabled=no];\\r\\n        :if ([:len \\\$lanRule] > 0) do={\\r\\n            :local lanCidr [/routing/rule/get (\\\$lanRule->0) src-address];\\r\\n            :do { /ip/firewall/connection/remove [find where src-address~\\\$lanCidr]; } on-error={};\\r\\n            :do { /ip/firewall/connection/remove [find where dst-address~\\\$lanCidr]; } on-error={};\\r\\n        };\\r\\n        /routing/table set \\\$rTab comment=\\\$currentGw;\\r\\n    };\\r\\n}\"\r\
    \n\r\
    \n:put \"[8/9] Netwatch...\"\r\
    \n:for i from=1 to=\$wanCount do={\r\
    \n    :local host (\$checkHosts->(\$i-1))\r\
    \n    /tool netwatch add comment=(\"ISP\" . \$i . \"_check\") host=\$host interval=5s startup-delay=10s timeout=1s type=icmp down-script=\"/ip route disable [find comment=\\\"ISP\$i\\\"]; /system script run clear_conn;\" up-script=\"/ip route enable [find comment=\\\"ISP\$i\\\"]; /system script run clear_conn;\"\r\
    \n}\r\
    \n\r\
    \n:put \"[9/9] LED Status Monitor & System Finalization...\"\r\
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
    \n    /system scheduler add name=\"isp_led_monitor\" interval=10s start-time=startup comment=(\"Visual status monitor for \" . \$wanCount . \" WANs\") on-event=\":local wanCnt \$wanCount;\\r\\n:local ledList [/system leds find where leds~\\\"user-led\\\"];\\r\\n:if ([:len \\\$ledList] > 0) do={\\r\\n    :local ledId (\\\$ledList->0);\\r\\n    :local anyDown false;\\r\\n    :local isDown [:toarray \\\"\\\"];\\r\\n    :for w from=1 to=\\\$wanCnt do={\\r\\n        :local nw [/tool netwatch find comment=(\\\"ISP\\\" . \\\$w . \\\"_check\\\")];\\r\\n        :if ([:len \\\$nw] > 0) do={\\r\\n            :if ([/tool netwatch get (\\\$nw->0) status] = \\\"down\\\") do={\\r\\n                :set (\\\$isDown->(\\\"w\\\" . \\\$w)) true;\\r\\n                :set anyDown true;\\r\\n            } else={\\r\\n                :set (\\\$isDown->(\\\"w\\\" . \\\$w)) false;\\r\\n            }\\r\\n        }\\r\\n    }\\r\\n    :if (!\\\$anyDown) do={\\r\\n        :if ([/system leds get \\\$ledId type] != \\\"on\\\") do={\\r\\n            /system leds set \\\$ledId type=on;\\r\\n        }\\r\\n    } else={\\r\\n        /system leds set \\\$ledId type=off;\\r\\n        :delay 500ms;\\r\\n        :for w from=1 to=\\\$wanCnt do={\\r\\n            :if ((\\\$isDown->(\\\"w\\\" . \\\$w)) = true) do={\\r\\n                :for b from=1 to=\\\$w do={ \\r\\n                    /system leds set \\\$ledId type=on;\\r\\n                    :delay 300ms;\\r\\n                    /system leds set \\\$ledId type=off;\\r\\n                    :delay 300ms;\\r\\n                }\\r\\n                :if (\\\$w < \\\$wanCnt) do={\\r\\n                    :delay 700ms;\\r\\n                }\\r\\n            }\\r\\n        }\\r\\n    }\\r\\n}\"\r\
    \n    :put \"   -> 'user-led' detected! Scheduler 'isp_led_monitor' (every 10s) created for \$wanCount WAN(s).\"\r\
    \n} else={\r\
    \n    :put \"   -> No 'user-led' found on this MikroTik model. Skipping LED monitor.\"\r\
    \n}\r\
    \n\r\
    \n/system clock set time-zone-name=Europe/Kyiv\r\
    \n\r\
    \n/system ntp client set enabled=yes\r\
    \n:do {\r\
    \n    /system ntp client servers add address=0.ua.pool.ntp.org\r\
    \n    /system ntp client servers add address=1.ua.pool.ntp.org\r\
    \n} on-error={}\r\
    \n\r\
    \n/ip service set ftp disabled=yes\r\
    \n/ip service set telnet disabled=yes\r\
    \n/ip service set www disabled=yes\r\
    \n/ip service set api disabled=yes\r\
    \n/ip service set api-ssl disabled=yes\r\
    \n\r\
    \n:put \"\\n--- Configuration Applied Successfully ---\"\r\
    \n:put \"\\n\\nTo finish the configuration, go to Bridge -> Ports and add the desired interfaces to the appropriate LAN bridges.\"\r\
    \n:put \"\\nFor any questions or suggestions, please contact me on Signal: yurapolskoy.01\"\r\
    \n:put \"\\n\\nEnjoy!\\n\"\r\
    \n:put \"*** GLORY TO UKRAINE! ***\""
