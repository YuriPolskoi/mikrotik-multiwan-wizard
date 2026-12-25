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
:do { /system script remove [find name="clear_conn"] } on-error={}
:do { /system script remove [find name="isp_status_update"] } on-error={}
:do { /system script remove [find name="isp_led_check"] } on-error={}
:do { /system script remove [find name="isp_beep_check"] } on-error={}
/system script add dont-require-permissions=yes name=clear_conn owner=admin policy=ftp,reboot,read,write,policy,test,password,sniff,sensitive,romon source=":if ([:len [/system/script/job/find where script=\"clear_conn\"]] <= 2) do={\n\
:if ([:len [/system/script/job/find where script=\"clear_conn\"]] > 1) do={\n\
:delay 3s\n\
}\n\
:local nwIds [/tool/netwatch/find where (comment~\"^ISP[1-4]\\\$\" or comment~\"^ISP[1-4]-\")]\n\
:local upCount 0\n\
:local partialCount 0\n\
:local ispMap [:toarray \"\"]\n\
:local stMap [:toarray \"\"]\n\
:local lossMap [:toarray \"\"]\n\
:local nIdx 0\n\
:foreach nwId in=\$nwIds do={\n\
:local isp [/tool/netwatch/get \$nwId comment]\n\
:local st [:tostr [/tool/netwatch/get \$nwId status]]\n\
:local sent 0\n\
:local lossCnt 0\n\
:local lossPct 0\n\
:do { :set sent [:tonum [/tool/netwatch/get \$nwId sent-count]] } on-error={}\n\
:do { :set lossCnt [:tonum [/tool/netwatch/get \$nwId loss-count]] } on-error={}\n\
:if ([:typeof \$sent] != \"num\") do={ :set sent 0 }\n\
:if ([:typeof \$lossCnt] != \"num\") do={ :set lossCnt 0 }\n\
:if (\$sent > 0) do={\n\
:set lossPct ((\$lossCnt * 100) / \$sent)\n\
} else={\n\
:local lpRaw \"\"\n\
:do { :set lpRaw [:tostr [/tool/netwatch/get \$nwId loss-percent]] } on-error={}\n\
:if ([:len \$lpRaw] > 0) do={\n\
:local dPos [:find \$lpRaw \".\"]\n\
:if ([:typeof \$dPos] = \"num\") do={\n\
:set lossPct [:tonum [:pick \$lpRaw 0 \$dPos]]\n\
} else={\n\
:set lossPct [:tonum \$lpRaw]\n\
}\n\
:if ([:typeof \$lossPct] != \"num\") do={ :set lossPct 0 }\n\
} else={\n\
:if (\$st = \"down\") do={ :set lossPct 100 }\n\
}\n\
}\n\
:if (\$st = \"down\" && \$sent = 0 && \$lossPct = 0) do={\n\
:set lossPct 100\n\
}\n\
:if (\$st != \"down\") do={\n\
:set upCount (\$upCount + 1)\n\
} else={\n\
:if (\$lossPct < 100) do={\n\
:set partialCount (\$partialCount + 1)\n\
}\n\
}\n\
:set (\$ispMap->\$nIdx) \$isp\n\
:set (\$stMap->\$nIdx) \$st\n\
:set (\$lossMap->\$nIdx) \$lossPct\n\
:set nIdx (\$nIdx + 1)\n\
}\n\
:local routeChanged false\n\
:if (\$nIdx > 0) do={\n\
:for j from=0 to=(\$nIdx - 1) do={\n\
:local isp (\$ispMap->\$j)\n\
:local st (\$stMap->\$j)\n\
:local lossPct (\$lossMap->\$j)\n\
:local shouldEnable false\n\
:if (\$upCount > 0) do={\n\
:if (\$st != \"down\") do={ :set shouldEnable true }\n\
} else={\n\
:if (\$partialCount > 0) do={\n\
:if (\$lossPct < 100) do={ :set shouldEnable true }\n\
} else={\n\
:set shouldEnable true\n\
}\n\
}\n\
:local ispChanged false\n\
:foreach rId in=[/ip/route/find where comment=\$isp] do={\n\
:local isDis ([/ip/route/get \$rId disabled] = true)\n\
:if (\$shouldEnable && \$isDis) do={\n\
/ip/route/enable \$rId\n\
:set routeChanged true\n\
:set ispChanged true\n\
}\n\
:if ((!\$shouldEnable) && (!\$isDis)) do={\n\
/ip/route/disable \$rId\n\
:set routeChanged true\n\
:set ispChanged true\n\
}\n\
}\n\
:if (\$shouldEnable && \$ispChanged && \$st = \"down\" && \$upCount = 0 && \$partialCount > 0) do={\n\
:log warning (\"Multi-WAN Last-Resort: keeping degraded \" . \$isp . \" (\" . \$lossPct . \"% loss) active because no healthier WAN is available\")\n\
}\n\
}\n\
}\n\
:if (\$routeChanged) do={\n\
:delay 2s\n\
} else={\n\
:delay 1s\n\
}\n\
:foreach rTab in=[/routing/table/find name~\"rtab-LAN\"] do={\n\
:local tName [/routing/table/get \$rTab name]\n\
:local prevGw [/routing/table/get \$rTab comment]\n\
:local actRoute [/ip/route/find where routing-table=\$tName and dst-address=\"0.0.0.0/0\" and active=yes]\n\
:local currentGw \"none\"\n\
:local currentIsp \"NONE\"\n\
:if ([:len \$actRoute] > 0) do={\n\
:set currentGw [/ip/route/get (\$actRoute->0) gateway]\n\
:set currentIsp [/ip/route/get (\$actRoute->0) comment]\n\
}\n\
:if (\$currentGw != \$prevGw) do={\n\
:local lanName [:pick \$tName 5 [:len \$tName]]\n\
:if ([:len \$prevGw] > 0) do={\n\
:log warning (\"Multi-WAN Failover: \" . \$lanName . \" switched active gateway to \" . \$currentIsp . \" (\" . \$currentGw . \")\")\n\
}\n\
:local lanCidr \"\"\n\
:foreach rlId in=[/routing/rule/find where table=\$tName] do={\n\
:if (([/routing/rule/get \$rlId disabled] != true) && (\$lanCidr = \"\")) do={\n\
:set lanCidr [:tostr [/routing/rule/get \$rlId src-address]]\n\
}\n\
}\n\
:if ([:len \$lanCidr] > 0) do={\n\
:local slashPos [:find \$lanCidr \"/\"]\n\
:local netStr [:pick \$lanCidr 0 \$slashPos]\n\
:local maskNum [:tonum [:pick \$lanCidr (\$slashPos + 1) [:len \$lanCidr]]]\n\
:local d1 [:find \$netStr \".\"]\n\
:local d2 [:find \$netStr \".\" (\$d1 + 1)]\n\
:local d3 [:find \$netStr \".\" (\$d2 + 1)]\n\
:local oct1 [:pick \$netStr 0 \$d1]\n\
:local oct2 [:pick \$netStr (\$d1 + 1) \$d2]\n\
:local oct3 [:tonum [:pick \$netStr (\$d2 + 1) \$d3]]\n\
:local count 1\n\
:if (\$maskNum = 23) do={ :set count 2 }\n\
:if (\$maskNum = 22) do={ :set count 4 }\n\
:local oct3List [:tostr \$oct3]\n\
:if (\$count > 1) do={\n\
:for k from=1 to=(\$count - 1) do={\n\
:set oct3List (\$oct3List . \"|\" . (\$oct3 + \$k))\n\
}\n\
}\n\
:local lanRx (\"^\" . \$oct1 . \"[.]\" . \$oct2 . \"[.](\" . \$oct3List . \")[.]\")\n\
:do { /ip/firewall/connection/remove [find where (src-address~\$lanRx or dst-address~\$lanRx or reply-src-address~\$lanRx)] } on-error={}\n\
}\n\
/routing/table set \$rTab comment=\$currentGw\n\
}\n\
}\n\
}"
/system script add dont-require-permissions=no name=isp_status_update owner=admin policy=read,write,policy,test source=":local wanCnt 4\n\
:global IspStats\n\
:if ([:typeof \$IspStats] != \"array\") do={ :set IspStats [:toarray \"\"] }\n\
:local formatTime do={\n\
:local raw \$1\n\
:if ([:typeof \$raw] = \"nothing\" || [:len [:tostr \$raw]] = 0) do={ :return \"-\" }\n\
:if ([:typeof \$raw] = \"num\") do={\n\
:if (\$raw < 0 || \$raw > 10000000) do={ :return \"-\" }\n\
:return ((\$raw / 1000) . \".\" . ((\$raw % 1000) / 100) . \"ms\")\n\
}\n\
:local s [:tostr \$raw]\n\
:if (\$s ~ \"4294967\") do={ :return \"-\" }\n\
:local msPos [:find \$s \"ms\"]\n\
:if ([:typeof \$msPos] = \"num\") do={\n\
:local usPos [:find \$s \"us\"]\n\
:local msPart [:pick \$s 0 \$msPos]\n\
:local tenth \"0\"\n\
:if ([:typeof \$usPos] = \"num\" && \$usPos > (\$msPos + 2)) do={\n\
:set tenth [:pick \$s (\$msPos + 2) (\$msPos + 3)]\n\
}\n\
:return (\$msPart . \".\" . \$tenth . \"ms\")\n\
}\n\
:local dotPos [:find \$s \".\"]\n\
:if ([:typeof \$dotPos] = \"num\" && \$dotPos >= 6) do={\n\
:local sec [:tonum [:pick \$s (\$dotPos - 2) \$dotPos]]\n\
:local frac [:pick \$s (\$dotPos + 1) [:len \$s]]\n\
:while ([:len \$frac] < 4) do={ :set frac (\$frac . \"0\") }\n\
:local ms ((\$sec * 1000) + [:tonum [:pick \$frac 0 3]])\n\
:local tenth [:pick \$frac 3 4]\n\
:return (\$ms . \".\" . \$tenth . \"ms\")\n\
}\n\
:return \$s\n\
}\n\
:local foundArr [:toarray \"\"]\n\
:local ispArr [:toarray \"\"]\n\
:local stArr [:toarray \"\"]\n\
:local sentArr [:toarray \"\"]\n\
:local lossCntArr [:toarray \"\"]\n\
:local lossPctArr [:toarray \"\"]\n\
:local rttArr [:toarray \"\"]\n\
:local jitArr [:toarray \"\"]\n\
:local upCount 0\n\
:local partialCount 0\n\
:for idx from=1 to=\$wanCnt do={\n\
:local nwList [/tool netwatch find where (comment=(\"ISP\" . \$idx) or comment~(\"^ISP\" . \$idx . \"-\"))]\n\
:if ([:len \$nwList] > 0) do={\n\
:local nwId (\$nwList->0)\n\
:local isp [/tool netwatch get \$nwId comment]\n\
:local curStatus [:tostr [/tool netwatch get \$nwId status]]\n\
:local sent 0\n\
:local lossCnt 0\n\
:local lossPct 0\n\
:do { :set sent [:tonum [/tool netwatch get \$nwId sent-count]] } on-error={}\n\
:do { :set lossCnt [:tonum [/tool netwatch get \$nwId loss-count]] } on-error={}\n\
:if ([:typeof \$sent] != \"num\") do={ :set sent 0 }\n\
:if ([:typeof \$lossCnt] != \"num\") do={ :set lossCnt 0 }\n\
:if (\$sent > 0) do={\n\
:set lossPct ((\$lossCnt * 100) / \$sent)\n\
} else={\n\
:local lpRaw \"\"\n\
:do { :set lpRaw [:tostr [/tool netwatch get \$nwId loss-percent]] } on-error={}\n\
:if ([:len \$lpRaw] > 0) do={\n\
:local dPos [:find \$lpRaw \".\"]\n\
:if ([:typeof \$dPos] = \"num\") do={\n\
:set lossPct [:tonum [:pick \$lpRaw 0 \$dPos]]\n\
} else={\n\
:set lossPct [:tonum \$lpRaw]\n\
}\n\
:if ([:typeof \$lossPct] != \"num\") do={ :set lossPct 0 }\n\
}\n\
}\n\
:if (\$curStatus = \"down\" && \$sent = 0 && \$lossPct = 0) do={\n\
:set lossPct 100\n\
}\n\
:if (\$curStatus != \"down\") do={\n\
:set upCount (\$upCount + 1)\n\
} else={\n\
:if (\$lossPct < 100) do={\n\
:set partialCount (\$partialCount + 1)\n\
}\n\
}\n\
:local rttRaw \"\"\n\
:local jitRaw \"\"\n\
:do { :set rttRaw [/tool netwatch get \$nwId rtt-avg] } on-error={}\n\
:do { :set jitRaw [/tool netwatch get \$nwId rtt-jitter] } on-error={}\n\
:set (\$foundArr->\$idx) true\n\
:set (\$ispArr->\$idx) \$isp\n\
:set (\$stArr->\$idx) \$curStatus\n\
:set (\$sentArr->\$idx) \$sent\n\
:set (\$lossCntArr->\$idx) \$lossCnt\n\
:set (\$lossPctArr->\$idx) \$lossPct\n\
:set (\$rttArr->\$idx) \$rttRaw\n\
:set (\$jitArr->\$idx) \$jitRaw\n\
} else={\n\
:set (\$foundArr->\$idx) false\n\
}\n\
}\n\
:local needRouteSync false\n\
:for idx from=1 to=\$wanCnt do={\n\
:if ((\$foundArr->\$idx) = true) do={\n\
:local isp (\$ispArr->\$idx)\n\
:local curStatus (\$stArr->\$idx)\n\
:local sent (\$sentArr->\$idx)\n\
:local lossCnt (\$lossCntArr->\$idx)\n\
:local lossPct (\$lossPctArr->\$idx)\n\
:local shouldEnable false\n\
:if (\$upCount > 0) do={\n\
:if (\$curStatus != \"down\") do={ :set shouldEnable true }\n\
} else={\n\
:if (\$partialCount > 0) do={\n\
:if (\$lossPct < 100) do={ :set shouldEnable true }\n\
} else={\n\
:set shouldEnable true\n\
}\n\
}\n\
:foreach rId in=[/ip route find where comment=\$isp] do={\n\
:local isDis ([/ip route get \$rId disabled] = true)\n\
:if (\$shouldEnable && \$isDis) do={\n\
:set needRouteSync true\n\
}\n\
:if ((!\$shouldEnable) && (!\$isDis)) do={\n\
:set needRouteSync true\n\
}\n\
}\n\
:if (\$sent = 0 && \$curStatus != \"down\") do={\n\
:local initMsg (\"[\" . \$isp . \"] PROBING (waiting for first 10s window)...\")\n\
:if (\$idx = 1) do={ :global \"WAN1_Status\" \$initMsg }\n\
:if (\$idx = 2) do={ :global \"WAN2_Status\" \$initMsg }\n\
:if (\$idx = 3) do={ :global \"WAN3_Status\" \$initMsg }\n\
:if (\$idx = 4) do={ :global \"WAN4_Status\" \$initMsg }\n\
} else={\n\
:local rttStr \"timeout\"\n\
:local jitStr \"-\"\n\
:if (\$lossPct < 100) do={\n\
:set rttStr [\$formatTime (\$rttArr->\$idx)]\n\
:if (\$rttStr = \"-\") do={ :set rttStr \"timeout\" }\n\
:set jitStr [\$formatTime (\$jitArr->\$idx)]\n\
}\n\
:local stateTag \"ONLINE\"\n\
:if (\$curStatus = \"down\") do={\n\
:if (\$upCount = 0 && \$partialCount > 0 && \$lossPct < 100) do={\n\
:set stateTag \"LAST-RESORT\"\n\
} else={\n\
:set stateTag \"DOWN\"\n\
}\n\
} else={\n\
:if (\$lossPct > 0) do={\n\
:set stateTag \"DEGRADED\"\n\
}\n\
}\n\
:local evKey (\"ev\" . \$idx)\n\
:local maxKey (\"max\" . \$idx)\n\
:local prevKey (\"prev\" . \$idx)\n\
:local evCnt [:tonum (\$IspStats->\$evKey)]\n\
:if ([:typeof \$evCnt] != \"num\") do={ :set evCnt 0 }\n\
:local maxLoss [:tonum (\$IspStats->\$maxKey)]\n\
:if ([:typeof \$maxLoss] != \"num\") do={ :set maxLoss 0 }\n\
:local prevLoss [:tonum (\$IspStats->\$prevKey)]\n\
:if ([:typeof \$prevLoss] != \"num\") do={ :set prevLoss 0 }\n\
:if (\$lossPct > 0) do={\n\
:set evCnt (\$evCnt + 1)\n\
:if (\$lossPct > \$maxLoss) do={ :set maxLoss \$lossPct }\n\
:if (\$lossPct >= 10 && \$lossPct != \$prevLoss) do={\n\
:log warning (\"ISP Monitor [\" . \$isp . \"]: packet loss \" . \$lossPct . \"% (\" . \$lossCnt . \"/\" . \$sent . \"), avg RTT: \" . \$rttStr . \", status: \" . \$stateTag)\n\
}\n\
} else={\n\
:if (\$prevLoss >= 10) do={\n\
:log info (\"ISP Monitor [\" . \$isp . \"]: packet loss cleared (0%), avg RTT: \" . \$rttStr)\n\
}\n\
}\n\
:set (\$IspStats->\$evKey) \$evCnt\n\
:set (\$IspStats->\$maxKey) \$maxLoss\n\
:set (\$IspStats->\$prevKey) \$lossPct\n\
:local summary (\"[\" . \$isp . \"] \" . \$stateTag . \" | Loss: \" . \$lossPct . \"% (\" . \$lossCnt . \"/\" . \$sent . \") | RTT: \" . \$rttStr . \" | Jitter: \" . \$jitStr . \" | LossEvents: \" . \$evCnt . \" (Max: \" . \$maxLoss . \"%)\")\n\
:if (\$idx = 1) do={ :global \"WAN1_Status\" \$summary }\n\
:if (\$idx = 2) do={ :global \"WAN2_Status\" \$summary }\n\
:if (\$idx = 3) do={ :global \"WAN3_Status\" \$summary }\n\
:if (\$idx = 4) do={ :global \"WAN4_Status\" \$summary }\n\
}\n\
}\n\
}\n\
:if (\$needRouteSync) do={\n\
/system script run clear_conn\n\
}"
/system script add dont-require-permissions=yes name=isp_led_check owner=admin policy=read,write,policy,test source=":local wanCnt [:len [/tool netwatch find where (comment~\"^ISP[1-4]\$\" or comment~\"^ISP[1-4]-\")]]\n\
:if (\$wanCnt < 2) do={ :set wanCnt 4 }\n\
:local ledList [/system leds find where leds~\"user-led\"]\n\
:if ([:len \$ledList] > 0) do={\n\
:local ledId (\$ledList->0)\n\
:local anyDown false\n\
:local isDown [:toarray \"\"]\n\
:for w from=1 to=\$wanCnt do={\n\
:local nw [/tool netwatch find where (comment=(\"ISP\" . \$w) or comment~(\"^ISP\" . \$w . \"-\"))]\n\
:if ([:len \$nw] > 0) do={\n\
:if ([/tool netwatch get (\$nw->0) status] = \"down\") do={\n\
:set (\$isDown->(\"w\" . \$w)) true\n\
:set anyDown true\n\
} else={\n\
:set (\$isDown->(\"w\" . \$w)) false\n\
}\n\
}\n\
}\n\
:if (!\$anyDown) do={\n\
:if ([/system leds get \$ledId type] != \"on\") do={\n\
/system leds set \$ledId type=on\n\
}\n\
} else={\n\
:if ([/system leds get \$ledId type] != \"off\") do={\n\
/system leds set \$ledId type=off\n\
}\n\
:delay 300ms\n\
:for w from=1 to=\$wanCnt do={\n\
:if ((\$isDown->(\"w\" . \$w)) = true) do={\n\
:for b from=1 to=\$w do={\n\
/blink duration=250ms\n\
:delay 350ms\n\
}\n\
:if (\$w < \$wanCnt) do={\n\
:delay 700ms\n\
}\n\
}\n\
}\n\
}\n\
}"
/system script add dont-require-permissions=no name=isp_beep_check owner=admin policy=read,write,policy,test source=":if ([:len [/system/script/job/find where script=\"isp_beep_check\"]] <= 1) do={\n\
:global IspStats\n\
:if ([:typeof \$IspStats] != \"array\") do={ :set IspStats [:toarray \"\"] }\n\
:local todoWan [:toarray \"\"]\n\
:local todoDir [:toarray \"\"]\n\
:local todoCnt 0\n\
:for w from=1 to=4 do={\n\
:local nw [/tool netwatch find where (comment=(\"ISP\" . \$w) or comment~(\"^ISP\" . \$w . \"-\"))]\n\
:if ([:len \$nw] > 0) do={\n\
:local curSt [:tostr [/tool netwatch get (\$nw->0) status]]\n\
:if (\$curSt = \"up\" || \$curSt = \"down\") do={\n\
:local bKey (\"beepSt\" . \$w)\n\
:local prevSt [:tostr (\$IspStats->\$bKey)]\n\
:if ([:len \$prevSt] = 0) do={\n\
:set (\$IspStats->\$bKey) \$curSt\n\
} else={\n\
:if (\$prevSt != \$curSt) do={\n\
:set (\$IspStats->\$bKey) \$curSt\n\
:set (\$todoWan->\$todoCnt) \$w\n\
:set (\$todoDir->\$todoCnt) \$curSt\n\
:set todoCnt (\$todoCnt + 1)\n\
}\n\
}\n\
}\n\
}\n\
}\n\
:if (\$todoCnt > 0) do={\n\
:for idx from=0 to=(\$todoCnt - 1) do={\n\
:if (\$idx > 0) do={ :delay 800ms }\n\
:local wNum (\$todoWan->\$idx)\n\
:local dir (\$todoDir->\$idx)\n\
:if (\$dir = \"down\") do={\n\
:do {\n\
:beep frequency=1320 length=120ms; :delay 150ms\n\
:beep frequency=1046 length=120ms; :delay 150ms\n\
:beep frequency=784 length=140ms; :delay 700ms\n\
:for b from=1 to=\$wNum do={ :beep frequency=660 length=350ms; :delay 500ms }\n\
} on-error={}\n\
}\n\
:if (\$dir = \"up\") do={\n\
:do {\n\
:beep frequency=784 length=120ms; :delay 150ms\n\
:beep frequency=1046 length=120ms; :delay 150ms\n\
:beep frequency=1320 length=140ms; :delay 700ms\n\
:for b from=1 to=\$wNum do={ :beep frequency=1568 length=350ms; :delay 500ms }\n\
} on-error={}\n\
}\n\
}\n\
}\n\
}"
/system script add dont-require-permissions=no name=script-setup owner=admin policy=ftp,reboot,read,write,policy,test,password,sniff,sensitive,romon source=":put \"\\n-----------------------------------------------------------------------------------------------\"\n\
:put \"-------------------------------- Starting Configuration Wizard --------------------------------\"\n\
:put \"-----------------------------------------------------------------------------------------------\"\n\
:put \"\\n*** Welcome to Multi-WAN/Multi-LAN Failover Wizard (FastTrack Edition) by Yurii Polskoi & Gemini ***\"\n\
:put \"If this script doesn't work, please contact me on Signal: yurapolskoy.01\"\n\
:put \"\\nNOTE / TIP:\"\n\
:put \"  - No changes are made to your router while entering settings.\"\n\
:put \"  - If you make a mistake at any prompt, press Ctrl + C to abort safely and run the script again,\"\n\
:put \"    OR finish the prompts and type 'retry' on the Configuration Summary screen to re-enter.\"\n\
{\n\
:local osVer [/system resource get version]\n\
:local dot1 [:find \$osVer \".\"]\n\
:local major [:tonum [:pick \$osVer 0 \$dot1]]\n\
:local minorStr \"\"\n\
:local pos (\$dot1 + 1)\n\
:local verLen [:len \$osVer]\n\
:local readDigits true\n\
:while (\$pos < \$verLen && \$readDigits) do={\n\
:local ch [:pick \$osVer \$pos (\$pos + 1)]\n\
:if ([:typeof [:find \"0123456789\" \$ch]] = \"num\") do={\n\
:set minorStr (\$minorStr . \$ch)\n\
:set pos (\$pos + 1)\n\
} else={\n\
:set readDigits false\n\
}\n\
}\n\
:local minor [:tonum \$minorStr]\n\
:if ([:typeof \$major] != \"num\" || [:typeof \$minor] != \"num\" || \$major < 7 || (\$major = 7 && \$minor < 19)) do={\n\
:put \"Please update your router to the latest long term or stable RouterOS v7 firmware.\"\n\
:error \"!!!Update required!!! Current version \$osVer is below 7.19!\"\n\
}\n\
}\n\
{\n\
 :local devMode \"\"\n\
 :local schedAllowed true\n\
 :local hsAllowed true\n\
 :local pendUpd \"\"\n\
 :do { :set devMode [:tostr [/system device-mode get mode]] } on-error={}\n\
 :do { :set schedAllowed [/system device-mode get scheduler] } on-error={}\n\
 :do { :set hsAllowed [/system device-mode get hotspot] } on-error={}\n\
 :do { :set pendUpd [:tostr [/system device-mode get update]] } on-error={}\n\
 :if ((\$devMode != \"\" && \$devMode != \"advanced\" && \$devMode != \"enterprise\") || (\$schedAllowed = false) || (\$hsAllowed = false)) do={\n\
  :put \"\\n===============================================================================================\"\n\
  :put \"                         ATTENTION: DEVICE-MODE RESTRICTION DETECTED!\"\n\
  :put \"===============================================================================================\"\n\
  :put (\"  Current device-mode : \" . \$devMode . \" (scheduler=\" . [:tostr \$schedAllowed] . \", hotspot=\" . [:tostr \$hsAllowed] . \")\")\n\
  :put \"  RouterOS blocks /system/scheduler (and Hotspot) in 'home'/'basic' mode unless 'advanced' is active.\"\n\
  :if ([:len \$pendUpd] > 0) do={\n\
   :put (\"\\n  Pending device-mode update is already active: \" . \$pendUpd)\n\
  } else={\n\
   :local ansMode \"\"\n\
   :while (\$ansMode != \"yes\" && \$ansMode != \"no\") do={\n\
    :put \"\\n  Initiate switch to 'advanced' device-mode now (10m confirmation window)\? (yes/no):\"\n\
    :set ansMode [/terminal ask]\n\
    :if (\$ansMode != \"yes\" && \$ansMode != \"no\") do={\n\
     :put \"  Error: Please answer 'yes' or 'no'!\"\n\
    }\n\
   }\n\
   :if (\$ansMode = \"no\") do={\n\
    :error \"Aborted: Switch device-mode to 'advanced' (/system/device-mode/update mode=advanced) before running wizard.\"\n\
   }\n\
   :local updOk false\n\
   :do {\n\
    /system device-mode update mode=advanced activation-timeout=10m\n\
    :set updOk true\n\
   } on-error={}\n\
   :if (!\$updOk) do={\n\
    :do {\n\
     /system device-mode update mode=enterprise activation-timeout=10m\n\
     :set updOk true\n\
    } on-error={}\n\
   }\n\
   :if (!\$updOk) do={\n\
    :put \"\\n  Could not start device-mode update automatically (check '/system/device-mode/print' for attempt-count).\"\n\
    :error \"Run '/system/device-mode/update mode=advanced' manually, physically power-cycle/press button, then re-run wizard.\"\n\
   }\n\
  }\n\
  :put \"\\n  ACTION REQUIRED TO CONFIRM DEVICE-MODE CHANGE (WITHIN 10 MINUTES):\"\n\
  :put \"    1. Physically press the router's MODE / RESET button once,\"\n\
  :put \"       OR unplug the power cable (PoE/DC) and plug it back in (cold power-cycle).\"\n\
  :put \"    IMPORTANT: A software '/system reboot' WILL CANCEL the device-mode change — do NOT use software reboot!\"\n\
  :put \"    2. Wait for the router to boot up, reconnect via Winbox, and run:\"\n\
  :put \"       /system/script/run script-setup\"\n\
  :put \"===============================================================================================\"\n\
  :error \"Waiting for physical confirmation (button press or power-cycle) to activate 'advanced' device-mode.\"\n\
 }\n\
}\n\
:local UserConfig [:toarray \"\"]\n\
:local adminMode \"update_user\"\n\
:local adminUser \"admin\"\n\
:local adminPass \"\"\n\
:local wanCount 0\n\
:local lanCount 0\n\
:local enableGraphing \"no\"\n\
:local enableBeeper \"no\"\n\
:local configConfirmed false\n\
:while (\$configConfirmed = false) do={\n\
:set UserConfig [:toarray \"\"]\n\
:put \"\\n---------- Router Administrator Security ----------\"\n\
:local hasDefaultAdmin ([:len [/user find where name=\"admin\"]] > 0)\n\
:set adminMode \"update_user\"\n\
:set adminUser \"admin\"\n\
:set adminPass \"\"\n\
:local validAdminName false\n\
:while (\$validAdminName = false) do={\n\
:if (\$hasDefaultAdmin) do={\n\
:put \"\\nEnter a NEW administrator username (group 'full') to replace 'admin'\"\n\
:put \"(or press Enter to keep 'admin' and set a new password for it):\"\n\
} else={\n\
:put \"\\nDefault 'admin' account is already absent.\"\n\
:put \"Enter a username to create/update a 'full' administrator (or press Enter to keep existing accounts unchanged):\"\n\
}\n\
:local rawUser [/terminal ask]\n\
:if ([:len \$rawUser] = 0) do={\n\
:if (\$hasDefaultAdmin) do={\n\
:set adminMode \"update_user\"\n\
:set adminUser \"admin\"\n\
:put \"   -> Keeping username 'admin' (password change required).\"\n\
} else={\n\
:set adminMode \"skip\"\n\
:set adminUser \"\"\n\
:put \"   -> Keeping existing administrator accounts unchanged.\"\n\
}\n\
:set validAdminName true\n\
} else={\n\
:if ([:len \$rawUser] <= 32 && (\$rawUser ~ \"^[A-Za-z0-9_.-]+\\\$\")) do={\n\
:if (\$rawUser = \"admin\") do={\n\
:set adminMode \"update_user\"\n\
:set adminUser \"admin\"\n\
:put \"   -> Username 'admin' selected (password change required).\"\n\
} else={\n\
:if (\$hasDefaultAdmin) do={\n\
:set adminMode \"replace_admin\"\n\
:put \"   -> New administrator '\$rawUser' will be created and default 'admin' will be removed.\"\n\
} else={\n\
:set adminMode \"update_user\"\n\
:put \"   -> Administrator '\$rawUser' will be created/updated.\"\n\
}\n\
:set adminUser \$rawUser\n\
}\n\
:set validAdminName true\n\
} else={\n\
:put \"Error: Username must be 1-32 characters using only Latin letters (A-Z, a-z), digits (0-9), '_', '.' or '-'!\"\n\
}\n\
}\n\
}\n\
:if (\$adminMode != \"skip\") do={\n\
:local upperSet \"ABCDEFGHIJKLMNOPQRSTUVWXYZ\"\n\
:local lowerSet \"abcdefghijklmnopqrstuvwxyz\"\n\
:local digitSet \"0123456789\"\n\
:local specialSet \"!@#\\\$%^&*()_-+=[]{}:;.,/~<>|\"\n\
:put \"\\nPassword complexity requirements for '\$adminUser':\"\n\
:put \"  - Minimum 8 characters\"\n\
:put \"  - At least 1 uppercase Latin letter (A-Z)\"\n\
:put \"  - At least 1 lowercase Latin letter (a-z)\"\n\
:put \"  - At least 1 digit (0-9)\"\n\
:put \"  - At least 1 special character from the allowed list:\"\n\
:put \"    ! @ # \\\$ % ^ & * ( ) _ - + = [ ] { } : ; . , / ~ < > |\"\n\
:put \"    (Note: '\?' is not supported because RouterOS terminal intercepts it for help)\"\n\
:local validPass false\n\
:while (\$validPass = false) do={\n\
:put \"\\nEnter new password for '\$adminUser':\"\n\
:local pass1 [/terminal ask]\n\
:local pLen [:len \$pass1]\n\
:if (\$pLen < 8) do={\n\
:put \"Error: Password is too short (\$pLen chars). Minimum length is 8 characters!\"\n\
} else={\n\
:local hasUpper false\n\
:local hasLower false\n\
:local hasDigit false\n\
:local hasSpecial false\n\
:local hasInvalid false\n\
:local badChar \"\"\n\
:for idx from=0 to=(\$pLen - 1) do={\n\
:local ch [:pick \$pass1 \$idx (\$idx + 1)]\n\
:if ([:typeof [:find \$upperSet \$ch]] = \"num\") do={\n\
:set hasUpper true\n\
} else={\n\
:if ([:typeof [:find \$lowerSet \$ch]] = \"num\") do={\n\
:set hasLower true\n\
} else={\n\
:if ([:typeof [:find \$digitSet \$ch]] = \"num\") do={\n\
:set hasDigit true\n\
} else={\n\
:if ([:typeof [:find \$specialSet \$ch]] = \"num\") do={\n\
:set hasSpecial true\n\
} else={\n\
:set hasInvalid true\n\
:if (\$badChar = \"\") do={ :set badChar \$ch }\n\
}\n\
}\n\
}\n\
}\n\
}\n\
:if (\$hasInvalid) do={\n\
:put \"Error: Password contains unsupported character '\$badChar' (check keyboard layout, spaces, quotes or backslash)!\"\n\
:put \"Allowed special characters: ! @ # \\\$ % ^ & * ( ) _ - + = [ ] { } : ; . , / ~ < > |\"\n\
} else={\n\
:if (!\$hasUpper || !\$hasLower || !\$hasDigit || !\$hasSpecial) do={\n\
:if (!\$hasUpper) do={ :put \"Error: Password must include at least 1 uppercase letter (A-Z)!\" }\n\
:if (!\$hasLower) do={ :put \"Error: Password must include at least 1 lowercase letter (a-z)!\" }\n\
:if (!\$hasDigit) do={ :put \"Error: Password must include at least 1 digit (0-9)!\" }\n\
:if (!\$hasSpecial) do={\n\
:put \"Error: Password must include at least 1 special character from:\"\n\
:put \"       ! @ # \\\$ % ^ & * ( ) _ - + = [ ] { } : ; . , / ~ < > |\"\n\
}\n\
} else={\n\
:put \"Re-enter password for '\$adminUser' to confirm:\"\n\
:local pass2 [/terminal ask]\n\
:if (\$pass1 != \$pass2) do={\n\
:put \"Error: Passwords do not match! Please enter the password again.\"\n\
} else={\n\
:set adminPass \$pass1\n\
:set validPass true\n\
:put \"   -> Password accepted and verified.\"\n\
}\n\
}\n\
}\n\
}\n\
}\n\
}\n\
:put \"\\n---------- WAN configuration ----------\"\n\
:set wanCount 0\n\
:while (\$wanCount < 2 || \$wanCount > 4) do={\n\
:put \"\\nEnter the number of WAN interfaces (2-4):\"\n\
:local rawCnt [:tonum [/terminal ask]]\n\
:if ([:typeof \$rawCnt] = \"num\") do={\n\
:set wanCount \$rawCnt\n\
}\n\
:if (\$wanCount < 2 || \$wanCount > 4) do={\n\
:put \"Error: Please enter a number from 2 to 4!\"\n\
}\n\
}\n\
:for i from=1 to=\$wanCount do={\n\
:local wanName (\"WAN\" . \$i)\n\
:put \"\\n--- Settings for \$wanName ---\"\n\
:local physInt \"\"\n\
:local isVlan \"\"\n\
:local vlanId 0\n\
:local validWanPort false\n\
:while (\$validWanPort = false) do={\n\
:local validInt false\n\
:while (\$validInt = false) do={\n\
:put \"Enter physical interface for \$wanName (default name, e.g., ether1, sfp1, sfp-sfpplus1):\"\n\
:set physInt [/terminal ask]\n\
:local matchedIf [/interface find where default-name=\$physInt]\n\
:if ([:len \$matchedIf] = 0 && [:len \$physInt] > 0) do={\n\
:set matchedIf [/interface find where (name=\$physInt and (type=\"ether\" or type=\"sfp\" or type=\"sfp-plus\"))]\n\
}\n\
:if ([:len \$physInt] > 0 && [:len \$matchedIf] > 0) do={\n\
:local realDef [/interface get (\$matchedIf->0) default-name]\n\
:if ([:len \$realDef] > 0) do={ :set physInt \$realDef }\n\
:set validInt true\n\
} else={\n\
:put \"Error: Interface '\$physInt' does not exist!\"\n\
}\n\
}\n\
:set isVlan \"\"\n\
:while (\$isVlan != \"yes\" && \$isVlan != \"no\") do={\n\
:put \"\\nUse VLAN for \$wanName\? (yes/no):\"\n\
:set isVlan [/terminal ask]\n\
:if (\$isVlan != \"yes\" && \$isVlan != \"no\") do={\n\
:put \"Error: Please answer 'yes' or 'no'!\"\n\
}\n\
}\n\
:set vlanId 0\n\
:if (\$isVlan = \"yes\") do={\n\
:while (\$vlanId < 2 || \$vlanId > 4094) do={\n\
:put \"Enter VLAN ID (2-4094):\"\n\
:local rawVid [:tonum [/terminal ask]]\n\
:if ([:typeof \$rawVid] = \"num\") do={\n\
:set vlanId \$rawVid\n\
}\n\
:if (\$vlanId < 2 || \$vlanId > 4094) do={\n\
:put \"Error: VLAN ID must be between 2 and 4094!\"\n\
}\n\
}\n\
}\n\
:local conflict false\n\
:if (\$i > 1) do={\n\
:for prev from=1 to=(\$i - 1) do={\n\
:local prevPhys (\$UserConfig->(\"wan\" . \$prev . \"_phys\"))\n\
:local prevVlan (\$UserConfig->(\"wan\" . \$prev . \"_vlan\"))\n\
:local prevVid (\$UserConfig->(\"wan\" . \$prev . \"_vlanid\"))\n\
:if (\$physInt = \$prevPhys) do={\n\
:if (\$isVlan = \"no\" && \$prevVlan = \"no\") do={\n\
:set conflict true\n\
:put (\"Error: Untagged interface \" . \$physInt . \" is already used by WAN\" . \$prev . \"!\")\n\
}\n\
:if (\$isVlan = \"yes\" && \$prevVlan = \"yes\" && \$vlanId = \$prevVid) do={\n\
:set conflict true\n\
:put (\"Error: VLAN \" . \$vlanId . \" on \" . \$physInt . \" is already used by WAN\" . \$prev . \"!\")\n\
}\n\
}\n\
}\n\
}\n\
:if (!\$conflict) do={\n\
:set validWanPort true\n\
}\n\
}\n\
:local ispComment \"\"\n\
:local validComment false\n\
:while (\$validComment = false) do={\n\
:put \"\\nEnter provider name/comment for \$wanName (optional, e.g., Kyivstar, Starlink; press Enter to skip):\"\n\
:local rawComment [/terminal ask]\n\
:if ([:len \$rawComment] = 0) do={\n\
:set ispComment \"\"\n\
:set validComment true\n\
} else={\n\
:local cleaned \"\"\n\
:for cIdx from=0 to=([:len \$rawComment] - 1) do={\n\
:local ch [:pick \$rawComment \$cIdx (\$cIdx + 1)]\n\
:if (\$ch = \" \") do={ :set ch \"-\" }\n\
:set cleaned (\$cleaned . \$ch)\n\
}\n\
:if (\$cleaned ~ \"^[A-Za-z0-9_-]+\\\$\") do={\n\
:set ispComment \$cleaned\n\
:set validComment true\n\
} else={\n\
:put \"Error: Use only Latin letters (A-Z, a-z), numbers (0-9), spaces, '-' or '_'!\"\n\
}\n\
}\n\
}\n\
:local ispLabel (\"ISP\" . \$i)\n\
:if ([:len \$ispComment] > 0) do={\n\
:set ispLabel (\"ISP\" . \$i . \"-\" . \$ispComment)\n\
}\n\
:put \"   -> Provider label set to: \$ispLabel\"\n\
:local wanType \"\"\n\
:while (\$wanType != \"dhcp\" && \$wanType != \"static\" && \$wanType != \"pppoe\") do={\n\
:put \"\\nConnection type for \$wanName (\$ispLabel) (dhcp/static/pppoe):\"\n\
:set wanType [/terminal ask]\n\
:if (\$wanType != \"dhcp\" && \$wanType != \"static\" && \$wanType != \"pppoe\") do={\n\
:put \"Error: Connection type must be dhcp, static, or pppoe!\"\n\
}\n\
}\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_phys\")) \$physInt\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_type\")) \$wanType\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_vlan\")) \$isVlan\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_vlanid\")) \$vlanId\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_label\")) \$ispLabel\n\
:if (\$wanType = \"static\") do={\n\
:local validStaticIp false\n\
:while (\$validStaticIp = false) do={\n\
:put \"Enter IP/Mask for \$wanName (e.g., 203.0.113.2/24):\"\n\
:local rawWip [/terminal ask]\n\
:local slPos [:find \$rawWip \"/\"]\n\
:if ([:len \$slPos] > 0) do={\n\
:local wIpPart [:toip [:pick \$rawWip 0 \$slPos]]\n\
:local wMaskPart [:tonum [:pick \$rawWip (\$slPos + 1) [:len \$rawWip]]]\n\
:if ([:typeof \$wIpPart] = \"ip\" && [:typeof \$wMaskPart] = \"num\" && \$wMaskPart >= 1 && \$wMaskPart <= 32) do={\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_ip\")) (\$wIpPart . \"/\" . \$wMaskPart)\n\
:set validStaticIp true\n\
}\n\
}\n\
:if (!\$validStaticIp) do={\n\
:put \"Error: Invalid format! Use IP/Mask (e.g., 203.0.113.2/24).\"\n\
}\n\
}\n\
:local validStaticGw false\n\
:while (\$validStaticGw = false) do={\n\
:put \"Enter Gateway IP for \$wanName (e.g., 203.0.113.1):\"\n\
:local rawWgw [:toip [/terminal ask]]\n\
:if ([:typeof \$rawWgw] = \"ip\") do={\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_gw\")) [:tostr \$rawWgw]\n\
:set validStaticGw true\n\
} else={\n\
:put \"Error: Invalid IPv4 gateway address!\"\n\
}\n\
}\n\
}\n\
:if (\$wanType = \"pppoe\") do={\n\
:put \"PPPoE Username:\"\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_user\")) [/terminal ask]\n\
:put \"PPPoE Password:\"\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_pass\")) [/terminal ask]\n\
}\n\
}\n\
:put \"\\n---------- LAN configuration ----------\"\n\
:set lanCount 0\n\
:while (\$lanCount < 1 || \$lanCount > 4) do={\n\
:put \"\\nEnter the number of LAN networks (1-4):\"\n\
:local rawLanCnt [:tonum [/terminal ask]]\n\
:if ([:typeof \$rawLanCnt] = \"num\") do={\n\
:set lanCount \$rawLanCnt\n\
}\n\
:if (\$lanCount < 1 || \$lanCount > 4) do={\n\
:put \"Error: Please enter a number from 1 to 4!\"\n\
}\n\
}\n\
:for i from=1 to=\$lanCount do={\n\
:put \"\\n--- Settings for LAN\$i ---\"\n\
:local lanMask 0\n\
:while (\$lanMask != 24 && \$lanMask != 23 && \$lanMask != 22) do={\n\
:put \"Select subnet mask (24, 23 or 22):\"\n\
:local rawMask [:tonum [/terminal ask]]\n\
:if ([:typeof \$rawMask] = \"num\") do={\n\
:set lanMask \$rawMask\n\
}\n\
:if (\$lanMask != 24 && \$lanMask != 23 && \$lanMask != 22) do={\n\
:put \"Error: Mask must be 24, 23, or 22!\"\n\
}\n\
}\n\
:local netmask 255.255.255.0\n\
:local wildcard 0.0.0.255\n\
:if (\$lanMask = 23) do={\n\
:set netmask 255.255.254.0\n\
:set wildcard 0.0.1.255\n\
}\n\
:if (\$lanMask = 22) do={\n\
:set netmask 255.255.252.0\n\
:set wildcard 0.0.3.255\n\
}\n\
:local lanIp 0.0.0.0\n\
:local netAddr 0.0.0.0\n\
:local bcastAddr 0.0.0.0\n\
:local validIp false\n\
:while (\$validIp = false) do={\n\
:put \"Enter LAN\$i gateway IP - must be the FIRST IP in /\$lanMask subnet (without /mask, e.g., 192.168.0.1, 10.0.0.1):\"\n\
:local rawIp [/terminal ask]\n\
:local parsedIp [:toip \$rawIp]\n\
:if ([:typeof \$parsedIp] != \"ip\") do={\n\
:put \"Error: Invalid IPv4 address format!\"\n\
} else={\n\
:set netAddr (\$parsedIp & \$netmask)\n\
:set bcastAddr (\$netAddr | \$wildcard)\n\
:local expectedFirstIp (\$netAddr + 1)\n\
:local isPrivate ((\$parsedIp in 10.0.0.0/8) || (\$parsedIp in 172.16.0.0/12) || (\$parsedIp in 192.168.0.0/16))\n\
:if (!\$isPrivate) do={\n\
:put \"Error: IP must belong to a private range (10.0.0.0/8, 172.16.0.0/12, or 192.168.0.0/16)!\"\n\
} else={\n\
:if (\$parsedIp != \$expectedFirstIp) do={\n\
:put \"Error: For mask /\$lanMask (subnet \$netAddr/\$lanMask), the first usable IP is \$expectedFirstIp!\"\n\
} else={\n\
:local overlap false\n\
:if (\$i > 1) do={\n\
:for prev from=1 to=(\$i - 1) do={\n\
:local prevNet [:toip (\$UserConfig->(\"lan\" . \$prev . \"_net\"))]\n\
:local prevBcast [:toip (\$UserConfig->(\"lan\" . \$prev . \"_bcast\"))]\n\
:if ((\$netAddr <= \$prevBcast) && (\$bcastAddr >= \$prevNet)) do={\n\
:set overlap true\n\
:put (\"Error: Subnet \$netAddr/\$lanMask overlaps with LAN\" . \$prev . \" (\" . (\$UserConfig->(\"lan\" . \$prev . \"_cidr\")) . \")!\")\n\
}\n\
}\n\
}\n\
:if (!\$overlap) do={\n\
:set lanIp \$parsedIp\n\
:set validIp true\n\
}\n\
}\n\
}\n\
}\n\
}\n\
:local poolRange ((\$netAddr + 20) . \"-\" . (\$bcastAddr - 1))\n\
:local cidr (\$netAddr . \"/\" . \$lanMask)\n\
:put \"   -> Accepted: Gateway \$lanIp | Subnet \$cidr | DHCP Pool \$poolRange\"\n\
:set (\$UserConfig->(\"lan\" . \$i . \"_ip\")) [:tostr \$lanIp]\n\
:set (\$UserConfig->(\"lan\" . \$i . \"_mask\")) [:tostr \$lanMask]\n\
:set (\$UserConfig->(\"lan\" . \$i . \"_net\")) [:tostr \$netAddr]\n\
:set (\$UserConfig->(\"lan\" . \$i . \"_bcast\")) [:tostr \$bcastAddr]\n\
:set (\$UserConfig->(\"lan\" . \$i . \"_cidr\")) \$cidr\n\
:set (\$UserConfig->(\"lan\" . \$i . \"_pool\")) \$poolRange\n\
:local usedWans [:toarray \"\"]\n\
:for p from=1 to=\$wanCount do={\n\
:local pWan 0\n\
:local validPrio false\n\
:while (\$validPrio = false) do={\n\
:put \"Enter WAN number (1-\$wanCount) for LAN\$i Priority \$p:\"\n\
:local rawPrio [:tonum [/terminal ask]]\n\
:if ([:typeof \$rawPrio] = \"num\") do={\n\
:set pWan \$rawPrio\n\
} else={\n\
:set pWan 0\n\
}\n\
:if (\$pWan < 1 || \$pWan > \$wanCount) do={\n\
:put \"Error: Enter a number between 1 and \$wanCount!\"\n\
} else={\n\
:if ((\$usedWans->(\"wan\" . \$pWan)) = true) do={\n\
:put (\"Error: WAN\" . \$pWan . \" (\" . (\$UserConfig->(\"wan\" . \$pWan . \"_label\")) . \") is already assigned to a higher priority for LAN\" . \$i . \"!\")\n\
} else={\n\
:set (\$usedWans->(\"wan\" . \$pWan)) true\n\
:set validPrio true\n\
}\n\
}\n\
}\n\
:set (\$UserConfig->(\"lan\" . \$i . \"_prio\" . \$p)) \$pWan\n\
}\n\
}\n\
:put \"\\n---------- LAN Ethernet Port Assignment (ether1..ether24) ----------\"\n\
:local autoAssignLan1 \"no\"\n\
:if (\$lanCount = 1) do={\n\
:local freePureCount 0\n\
:for p from=1 to=24 do={\n\
:local pName (\"ether\" . \$p)\n\
:if ([:len [/interface find where default-name=\$pName]] > 0) do={\n\
:local usedAnyWan false\n\
:for w from=1 to=\$wanCount do={\n\
:if ((\$UserConfig->(\"wan\" . \$w . \"_phys\")) = \$pName) do={\n\
:set usedAnyWan true\n\
}\n\
}\n\
:if (!\$usedAnyWan) do={\n\
:set freePureCount (\$freePureCount + 1)\n\
}\n\
}\n\
}\n\
:if (\$freePureCount > 0) do={\n\
:set autoAssignLan1 \"\"\n\
:while (\$autoAssignLan1 != \"yes\" && \$autoAssignLan1 != \"no\") do={\n\
:put \"\\nOnly 1 LAN configured (LAN1). Automatically assign all \$freePureCount unused Ethernet ports to bridge-LAN1\? (yes/no):\"\n\
:set autoAssignLan1 [/terminal ask]\n\
:if (\$autoAssignLan1 != \"yes\" && \$autoAssignLan1 != \"no\") do={\n\
:put \"Error: Please answer 'yes' or 'no'!\"\n\
}\n\
}\n\
}\n\
}\n\
:for p from=1 to=24 do={\n\
:local pName (\"ether\" . \$p)\n\
:if ([:len [/interface find where default-name=\$pName]] > 0) do={\n\
:local isUntaggedWan false\n\
:local hasWanVlan false\n\
:local wanOwner \"\"\n\
:for w from=1 to=\$wanCount do={\n\
:if ((\$UserConfig->(\"wan\" . \$w . \"_phys\")) = \$pName) do={\n\
:if ((\$UserConfig->(\"wan\" . \$w . \"_vlan\")) = \"yes\") do={\n\
:set hasWanVlan true\n\
} else={\n\
:set isUntaggedWan true\n\
:set wanOwner (\$UserConfig->(\"wan\" . \$w . \"_label\"))\n\
}\n\
}\n\
}\n\
:if (\$isUntaggedWan) do={\n\
:put \"   [Skip] \$pName is used as untagged WAN (\$wanOwner)\"\n\
:set (\$UserConfig->(\"port_\" . \$pName)) 0\n\
} else={\n\
:if (\$lanCount = 1 && \$autoAssignLan1 = \"yes\" && !\$hasWanVlan) do={\n\
:set (\$UserConfig->(\"port_\" . \$pName)) 1\n\
:put \"   -> \$pName assigned to bridge-LAN1\"\n\
} else={\n\
:local selLan -1\n\
:local validPortSel false\n\
:while (\$validPortSel = false) do={\n\
:if (\$hasWanVlan) do={\n\
:put \"\\nAssign \$pName [carries WAN VLAN] to LAN number (1-\$lanCount, or 0 to leave unassigned):\"\n\
} else={\n\
:put \"\\nAssign \$pName to LAN number (1-\$lanCount, or 0 to leave unassigned):\"\n\
}\n\
:local rawSel [/terminal ask]\n\
:if ([:len \$rawSel] > 0) do={\n\
:local numSel [:tonum \$rawSel]\n\
:if ([:typeof \$numSel] = \"num\" && \$numSel >= 0 && \$numSel <= \$lanCount) do={\n\
:set selLan \$numSel\n\
:set validPortSel true\n\
}\n\
}\n\
:if (!\$validPortSel) do={\n\
:put \"Error: Enter a LAN number from 1 to \$lanCount, or 0 to skip!\"\n\
}\n\
}\n\
:set (\$UserConfig->(\"port_\" . \$pName)) \$selLan\n\
:if (\$selLan = 0) do={\n\
:put \"   -> \$pName left unassigned\"\n\
} else={\n\
:put \"   -> \$pName will be added to bridge-LAN\$selLan\"\n\
}\n\
}\n\
}\n\
}\n\
}\n\
:put \"\\n---------- Resource & Traffic Graphing (Tools -> Graphing) ----------\"\n\
:set enableGraphing \"\"\n\
:while (\$enableGraphing != \"yes\" && \$enableGraphing != \"no\") do={\n\
:put \"\\nEnable RAM-only Tools -> Graphing (store-on-disk=no, zero flash wear) for CPU/RAM, WANs & LAN bridges\? (yes/no):\"\n\
:set enableGraphing [/terminal ask]\n\
:if (\$enableGraphing != \"yes\" && \$enableGraphing != \"no\") do={\n\
:put \"Error: Please answer 'yes' or 'no'!\"\n\
}\n\
}\n\
:put \"\\n---------- Audible WAN Beeper Alerts ----------\"\n\
:set enableBeeper \"\"\n\
:while (\$enableBeeper != \"yes\" && \$enableBeeper != \"no\") do={\n\
:put \"\\nEnable audible beeper alerts for WAN Down/Up events (on routers with built-in speaker)\? (yes/no):\"\n\
:set enableBeeper [/terminal ask]\n\
:if (\$enableBeeper != \"yes\" && \$enableBeeper != \"no\") do={\n\
:put \"Error: Please answer 'yes' or 'no'!\"\n\
}\n\
}\n\
:put \"\\n===============================================================================================\"\n\
:put \"                                  CONFIGURATION SUMMARY\"\n\
:put \"===============================================================================================\"\n\
:if (\$adminMode = \"replace_admin\") do={\n\
:put (\"  [Admin Security]  New full admin: '\" . \$adminUser . \"' | Password: '\" . \$adminPass . \"' (default 'admin' will be REMOVED)\")\n\
}\n\
:if (\$adminMode = \"update_user\") do={\n\
:put (\"  [Admin Security]  Admin account:  '\" . \$adminUser . \"' | Password: '\" . \$adminPass . \"'\")\n\
}\n\
:if (\$adminMode = \"skip\") do={\n\
:put \"  [Admin Security]  Unchanged (keeping existing administrator accounts)\"\n\
}\n\
:put (\"\\n  [WAN Interfaces]  Total: \" . \$wanCount)\n\
:for w from=1 to=\$wanCount do={\n\
:local wPhys (\$UserConfig->(\"wan\" . \$w . \"_phys\"))\n\
:local wVlan (\$UserConfig->(\"wan\" . \$w . \"_vlan\"))\n\
:local wVid (\$UserConfig->(\"wan\" . \$w . \"_vlanid\"))\n\
:local wLbl (\$UserConfig->(\"wan\" . \$w . \"_label\"))\n\
:local wTyp (\$UserConfig->(\"wan\" . \$w . \"_type\"))\n\
:local portDesc \$wPhys\n\
:if (\$wVlan = \"yes\") do={\n\
:set portDesc (\$wPhys . \" (VLAN \" . \$wVid . \")\")\n\
}\n\
:local typeDesc \$wTyp\n\
:if (\$wTyp = \"static\") do={\n\
:set typeDesc (\"static | IP: \" . (\$UserConfig->(\"wan\" . \$w . \"_ip\")) . \" | GW: \" . (\$UserConfig->(\"wan\" . \$w . \"_gw\")))\n\
}\n\
:if (\$wTyp = \"pppoe\") do={\n\
:set typeDesc (\"pppoe | User: '\" . (\$UserConfig->(\"wan\" . \$w . \"_user\")) . \"' | Pass: '\" . (\$UserConfig->(\"wan\" . \$w . \"_pass\")) . \"'\")\n\
}\n\
:put (\"    - WAN\" . \$w . \" [\" . \$wLbl . \"]: port=\" . \$portDesc . \" | mode=\" . \$typeDesc)\n\
}\n\
:put (\"\\n  [LAN Networks]    Total: \" . \$lanCount)\n\
:for l from=1 to=\$lanCount do={\n\
:local lGw (\$UserConfig->(\"lan\" . \$l . \"_ip\"))\n\
:local lCidr (\$UserConfig->(\"lan\" . \$l . \"_cidr\"))\n\
:local lPool (\$UserConfig->(\"lan\" . \$l . \"_pool\"))\n\
:local prioChain \"\"\n\
:for p from=1 to=\$wanCount do={\n\
:local pw (\$UserConfig->(\"lan\" . \$l . \"_prio\" . \$p))\n\
:local plbl (\$UserConfig->(\"wan\" . \$pw . \"_label\"))\n\
:if (\$p = 1) do={\n\
:set prioChain (\"WAN\" . \$pw . \" (\" . \$plbl . \")\")\n\
} else={\n\
:set prioChain (\$prioChain . \" -> WAN\" . \$pw . \" (\" . \$plbl . \")\")\n\
}\n\
}\n\
:put (\"    - LAN\" . \$l . \" (bridge-LAN\" . \$l . \"): GW=\" . \$lGw . \" | Subnet=\" . \$lCidr . \" | DHCP=\" . \$lPool)\n\
:put (\"      Failover order: \" . \$prioChain)\n\
}\n\
:put \"\\n  [Ethernet Ports]\"\n\
:for l from=1 to=\$lanCount do={\n\
:local portList \"\"\n\
:for p from=1 to=24 do={\n\
:local pName (\"ether\" . \$p)\n\
:if ((\$UserConfig->(\"port_\" . \$pName)) = \$l) do={\n\
:if ([:len \$portList] = 0) do={\n\
:set portList \$pName\n\
} else={\n\
:set portList (\$portList . \", \" . \$pName)\n\
}\n\
}\n\
}\n\
:if ([:len \$portList] = 0) do={ :set portList \"(none)\" }\n\
:put (\"    - bridge-LAN\" . \$l . \": \" . \$portList)\n\
}\n\
:local unassList \"\"\n\
:for p from=1 to=24 do={\n\
:local pName (\"ether\" . \$p)\n\
:if ([:len [/interface find where default-name=\$pName]] > 0) do={\n\
:if ((\$UserConfig->(\"port_\" . \$pName)) = 0) do={\n\
:local isUntagWan false\n\
:for w from=1 to=\$wanCount do={\n\
:if (((\$UserConfig->(\"wan\" . \$w . \"_phys\")) = \$pName) && ((\$UserConfig->(\"wan\" . \$w . \"_vlan\")) = \"no\")) do={\n\
:set isUntagWan true\n\
}\n\
}\n\
:if (!\$isUntagWan) do={\n\
:if ([:len \$unassList] = 0) do={\n\
:set unassList \$pName\n\
} else={\n\
:set unassList (\$unassList . \", \" . \$pName)\n\
}\n\
}\n\
}\n\
}\n\
}\n\
:if ([:len \$unassList] > 0) do={\n\
:put (\"    - Unassigned:  \" . \$unassList)\n\
}\n\
:if (\$enableGraphing = \"yes\") do={\n\
:put (\"\\n  [Tools->Graphing] ENABLED (RAM-only, store-on-disk=no, allow-address=\" . (\$UserConfig->(\"lan1_cidr\")) . \")\")\n\
} else={\n\
:put \"\\n  [Tools->Graphing] DISABLED\"\n\
}\n\
:if (\$enableBeeper = \"yes\") do={\n\
:put \"  [Beeper Alerts]   ENABLED (mute/unmute anytime in System -> Scheduler -> isp_beep_monitor)\"\n\
} else={\n\
:put \"  [Beeper Alerts]   DISABLED (enable anytime in System -> Scheduler -> isp_beep_monitor)\"\n\
}\n\
:put \"===============================================================================================\"\n\
:local confirmAction \"\"\n\
:while (\$confirmAction != \"yes\" && \$confirmAction != \"retry\" && \$confirmAction != \"no\") do={\n\
:put \"\\nATTENTION!!! Typing 'yes' will CLEAR all current router settings and apply the configuration above!\"\n\
:put \"Proceed\? Type 'yes' to apply, 'retry' to re-enter settings from start, or 'no' to cancel:\"\n\
:set confirmAction [/terminal ask]\n\
:if (\$confirmAction != \"yes\" && \$confirmAction != \"retry\" && \$confirmAction != \"no\") do={\n\
:put \"Error: Please type 'yes', 'retry', or 'no'!\"\n\
}\n\
}\n\
:if (\$confirmAction = \"no\") do={\n\
:set adminPass \"\"\n\
:set UserConfig [:toarray \"\"]\n\
:error \"Configuration cancelled by user. Existing router settings were NOT modified.\"\n\
}\n\
:if (\$confirmAction = \"retry\") do={\n\
:set adminPass \"\"\n\
:set UserConfig [:toarray \"\"]\n\
:put \"\\n\\n\\n===============================================================================================\"\n\
:put \"====================== RESTARTING CONFIGURATION WIZARD (NEW ENTRY) ============================\"\n\
:put \"===============================================================================================\\n\"\n\
}\n\
:if (\$confirmAction = \"yes\") do={\n\
:set configConfirmed true\n\
}\n\
}\n\
:put \"\\n--- Configuration confirmed! Starting Cleanup & Construction Phase ---\\n\"\n\
:put \"[1/12] Cleaning up existing configuration...\"\n\
:do {/tool mac-server set allowed-interface-list=all} on-error={}\n\
:do {/tool mac-server mac-winbox set allowed-interface-list=all} on-error={}\n\
:do {/ip neighbor discovery-settings set discover-interface-list=all} on-error={}\n\
:do {/system scheduler remove [find name=\"isp_status_dashboard\"]} on-error={}\n\
:do {/system scheduler remove [find name=\"isp_led_monitor\"]} on-error={}\n\
:do {/system scheduler remove [find name=\"isp_beep_monitor\"]} on-error={}\n\
:do {/system scheduler remove [find name=\"initial_routes\"]} on-error={}\n\
:do {/system leds remove [find where leds~\"user-led\"]} on-error={}\n\
:do {/tool netwatch remove [find]} on-error={}\n\
:do {/tool graphing interface remove [find]} on-error={}\n\
:do {/tool graphing resource remove [find]} on-error={}\n\
:do {/tool graphing queue remove [find]} on-error={}\n\
:do {/system script environment remove [find where (name~\"^WAN[1-4]_Status\\\$\" or name=\"IspStats\" or name=\"UserConfig\")]} on-error={}\n\
:do {/ip address remove [find where !dynamic]} on-error={}\n\
:do {/ip dhcp-client remove [find where !dynamic]} on-error={}\n\
:do {/ip dhcp-server remove [find]} on-error={}\n\
:do {/ip dhcp-server network remove [find]} on-error={}\n\
:do {/ip dhcp-server lease remove [find where !dynamic]} on-error={}\n\
:do {/ip pool remove [find]} on-error={}\n\
:do {/interface bridge port remove [find where !dynamic]} on-error={}\n\
:do {/interface bridge remove [find where !dynamic]} on-error={}\n\
:do {/ip firewall filter remove [find where !dynamic]} on-error={}\n\
:do {/ip firewall nat remove [find where !dynamic]} on-error={}\n\
:do {/ip firewall mangle remove [find where !dynamic]} on-error={}\n\
:do {/ip firewall address-list remove [find where !dynamic]} on-error={}\n\
:do {/ip route remove [find where !dynamic]} on-error={}\n\
:do {/routing table remove [find where !dynamic]} on-error={}\n\
:do {/routing rule remove [find]} on-error={}\n\
:do {/interface vlan remove [find where !dynamic]} on-error={}\n\
:do {/interface list member remove [find where !dynamic]} on-error={}\n\
:do {/interface list remove [find where !builtin]} on-error={}\n\
:do {/interface pppoe-client remove [find]} on-error={}\n\
:do {/interface ppp-client remove [find]} on-error={}\n\
:do {/interface pptp-client remove [find]} on-error={}\n\
:do {/interface l2tp-client remove [find]} on-error={}\n\
:foreach i in=[/interface find where (type=ether or type=sfp or type=sfp-plus)] do={\n\
:local defName [/interface get \$i default-name]\n\
:local curName [/interface get \$i name]\n\
:local curComment [/interface get \$i comment]\n\
:if (\$curName != \$defName) do={\n\
/interface set \$i name=\$defName\n\
}\n\
:if (\$curComment != \"\") do={\n\
/interface set \$i comment=\"\"\n\
}\n\
}\n\
:put \"[2/12] Pre-WAN Security Hardening (Accounts, Services & Input Firewall)...\"\n\
/ip service set ftp disabled=yes\n\
/ip service set telnet disabled=yes\n\
/ip service set www disabled=yes\n\
/ip service set api disabled=yes\n\
/ip service set api-ssl disabled=yes\n\
:if (\$adminMode = \"replace_admin\") do={\n\
:if ([:len [/user find where name=\$adminUser]] > 0) do={\n\
/user set [find name=\$adminUser] group=full password=\$adminPass disabled=no\n\
} else={\n\
/user add name=\$adminUser group=full password=\$adminPass disabled=no\n\
}\n\
:if ([:len [/user find where name=\"admin\"]] > 0) do={\n\
/user set [find name=\"admin\"] password=\$adminPass\n\
}\n\
}\n\
:if (\$adminMode = \"update_user\") do={\n\
:if ([:len [/user find where name=\$adminUser]] > 0) do={\n\
/user set [find name=\$adminUser] group=full password=\$adminPass disabled=no\n\
} else={\n\
/user add name=\$adminUser group=full password=\$adminPass disabled=no\n\
}\n\
}\n\
:set adminPass \"\"\n\
/interface list add name=WAN\n\
/interface list add name=LAN\n\
/ip firewall filter add action=accept chain=input comment=\"ping allow\" in-interface-list=WAN protocol=icmp\n\
/ip firewall filter add action=accept chain=input comment=\"established, related, untracked\" connection-state=established,related,untracked\n\
/ip firewall filter add action=drop chain=input comment=\"invalid\" connection-state=invalid\n\
/ip firewall filter add action=accept chain=input comment=\"TEMP_MAC_WINBOX_SETUP\" dst-address=255.255.255.255 dst-port=20561 protocol=udp\n\
/ip firewall filter add action=drop chain=input comment=\"ALL from WAN\" in-interface-list=WAN\n\
:put \"[3/12] Creating LAN Bridges...\"\n\
:for i from=1 to=\$lanCount do={\n\
/interface bridge add name=(\"bridge-LAN\" . \$i) comment=(\"LAN\" . \$i . \" (\" . (\$UserConfig->(\"lan\" . \$i . \"_cidr\")) . \")\")\n\
/interface list member add interface=(\"bridge-LAN\" . \$i) list=LAN\n\
/ip address add address=((\$UserConfig->(\"lan\" . \$i . \"_ip\")) . \"/\" . (\$UserConfig->(\"lan\" . \$i . \"_mask\"))) interface=(\"bridge-LAN\" . \$i) comment=(\"Gateway LAN\" . \$i)\n\
/routing table add name=(\"rtab-LAN\" . \$i) fib\n\
}\n\
:put \"[4/12] Configuring WAN Interfaces and Renaming...\"\n\
:for i from=1 to=\$wanCount do={\n\
:local basePhys (\$UserConfig->(\"wan\" . \$i . \"_phys\"))\n\
:local ispLabel (\$UserConfig->(\"wan\" . \$i . \"_label\"))\n\
:local currentPhys \"\"\n\
:if ([:len [/interface find name=\$basePhys]] > 0) do={\n\
:set currentPhys \$basePhys\n\
} else={\n\
:set currentPhys [/interface get [find name~(\"^\" . \$basePhys . \"-WAN\")] name]\n\
}\n\
:local finalInt \"\"\n\
:if ((\$UserConfig->(\"wan\" . \$i . \"_vlan\")) = \"yes\") do={\n\
:local vId (\$UserConfig->(\"wan\" . \$i . \"_vlanid\"))\n\
:set finalInt (\"vlan\" . \$vId . \"-WAN\" . \$i)\n\
/interface vlan add name=\$finalInt vlan-id=\$vId interface=\$currentPhys comment=\$ispLabel\n\
} else={\n\
:if (\$currentPhys = \$basePhys) do={\n\
:set finalInt (\$basePhys . \"-WAN\" . \$i)\n\
/interface set [find name=\$currentPhys] name=\$finalInt comment=\$ispLabel\n\
} else={\n\
:set finalInt \$currentPhys\n\
}\n\
}\n\
:local wType (\$UserConfig->(\"wan\" . \$i . \"_type\"))\n\
:local gatewayVal \$finalInt\n\
/interface list member add interface=\$finalInt list=WAN\n\
:if (\$wType = \"dhcp\") do={\n\
/ip dhcp-client add interface=\$finalInt add-default-route=no use-peer-dns=no use-peer-ntp=no disabled=no comment=\$ispLabel \\\n\
script=\":if (\\\$bound = 1 && [:len \\\$\\\"gateway-address\\\"] > 0) do={\\r\\n    :local isp \\\"\$ispLabel\\\"\\r\\n    :local checkRoute [/ip route find where comment=(\\\$isp . \\\"-check\\\")]\\r\\n    :if ([:len \\\$checkRoute] > 0) do={\\r\\n        :local runGateway [/ip route get (\\\$checkRoute->0) gateway]\\r\\n        :local newGateway (\\\$\\\"gateway-address\\\" . \\\"%\\\" . \\\$\\\"interface\\\")\\r\\n        :if (\\\$newGateway != \\\$runGateway) do={\\r\\n            /ip route set [find where comment=\\\$isp] gateway=\\\$newGateway\\r\\n            /ip route set \\\$checkRoute gateway=\\\$newGateway\\r\\n        }\\r\\n    }\\r\\n}\"\n\
}\n\
:if (\$wType = \"static\") do={\n\
/ip address add address=(\$UserConfig->(\"wan\" . \$i . \"_ip\")) interface=\$finalInt comment=\$ispLabel\n\
:set gatewayVal (\$UserConfig->(\"wan\" . \$i . \"_gw\"))\n\
}\n\
:if (\$wType = \"pppoe\") do={\n\
:local pppoeName (\"pppoe-WAN\" . \$i)\n\
/interface pppoe-client add name=\$pppoeName interface=\$finalInt user=(\$UserConfig->(\"wan\" . \$i . \"_user\")) password=(\$UserConfig->(\"wan\" . \$i . \"_pass\")) add-default-route=no disabled=yes comment=\$ispLabel\n\
/interface list member add interface=\$pppoeName list=WAN\n\
/interface pppoe-client enable \$pppoeName\n\
:set gatewayVal \$pppoeName\n\
}\n\
:set (\$UserConfig->(\"wan\" . \$i . \"_active_gw\")) \$gatewayVal\n\
}\n\
:put \"[5/12] Initializing Routing & RPDB Routing Rules...\"\n\
:for i from=1 to=\$wanCount do={\n\
:local ispLabel (\$UserConfig->(\"wan\" . \$i . \"_label\"))\n\
:local gw (\$UserConfig->(\"wan\" . \$i . \"_active_gw\"))\n\
/routing table add name=(\"rtab-ISP\" . \$i) fib\n\
/ip route add disabled=no comment=\$ispLabel distance=(\$i * 10) dst-address=0.0.0.0/0 gateway=\$gw routing-table=main\n\
/ip route add disabled=no comment=(\$ispLabel . \"-check\") distance=1 dst-address=0.0.0.0/0 gateway=\$gw routing-table=(\"rtab-ISP\" . \$i)\n\
}\n\
:for l from=1 to=\$lanCount do={\n\
:for p from=1 to=\$wanCount do={\n\
:local pWan (\$UserConfig->(\"lan\" . \$l . \"_prio\" . \$p))\n\
:local pLabel (\$UserConfig->(\"wan\" . \$pWan . \"_label\"))\n\
:local dist (\$p * 10)\n\
:local gw (\$UserConfig->(\"wan\" . \$pWan . \"_active_gw\"))\n\
/ip route add disabled=no comment=\$pLabel distance=\$dist dst-address=0.0.0.0/0 gateway=\$gw routing-table=(\"rtab-LAN\" . \$l)\n\
}\n\
}\n\
:local checkHosts {\"9.9.9.9\"; \"1.1.1.1\"; \"8.8.4.4\"; \"208.67.222.222\"}\n\
:for i from=1 to=\$wanCount do={\n\
:local host (\$checkHosts->(\$i - 1))\n\
:local ispLabel (\$UserConfig->(\"wan\" . \$i . \"_label\"))\n\
/routing rule add disabled=no action=lookup-only-in-table dst-address=(\$host . \"/32\") table=(\"rtab-ISP\" . \$i) comment=(\"Force Netwatch host via \" . \$ispLabel)\n\
}\n\
:for l from=1 to=\$lanCount do={\n\
:local cidr (\$UserConfig->(\"lan\" . \$l . \"_cidr\"))\n\
/routing rule add disabled=no action=lookup-only-in-table dst-address=\$cidr table=main comment=(\"Keep destination LAN\" . \$l . \" in main table\")\n\
}\n\
:for l from=1 to=\$lanCount do={\n\
:local cidr (\$UserConfig->(\"lan\" . \$l . \"_cidr\"))\n\
/routing rule add disabled=no action=lookup src-address=\$cidr table=(\"rtab-LAN\" . \$l) comment=(\"Policy route for LAN\" . \$l)\n\
}\n\
:put \"[6/12] Configuring High-Density DNS & DHCP Servers (200-500+ clients)...\"\n\
:local totalRam [:tonum [/system resource get total-memory]]\n\
:local dnsCache \"16384KiB\"\n\
:local maxNeigh 8192\n\
:if ([:typeof \$totalRam] = \"num\") do={\n\
:if (\$totalRam >= 500000000) do={\n\
:set dnsCache \"32768KiB\"\n\
:set maxNeigh 16384\n\
} else={\n\
:if (\$totalRam < 200000000) do={\n\
:set dnsCache \"8192KiB\"\n\
:set maxNeigh 4096\n\
}\n\
}\n\
}\n\
/ip dns set allow-remote-requests=yes servers=8.8.8.8,1.0.0.1,208.67.220.220 \\\n\
cache-size=\$dnsCache cache-max-ttl=1d \\\n\
max-concurrent-queries=1000 max-concurrent-tcp-sessions=200 \\\n\
query-server-timeout=1s query-total-timeout=5s\n\
:put \"   -> DNS tuned: cache-size=\$dnsCache, max-queries=1000, max-tcp-sessions=200\"\n\
:for i from=1 to=\$lanCount do={\n\
:local lanIp (\$UserConfig->(\"lan\" . \$i . \"_ip\"))\n\
:local networkAddr (\$UserConfig->(\"lan\" . \$i . \"_cidr\"))\n\
:local poolRange (\$UserConfig->(\"lan\" . \$i . \"_pool\"))\n\
:local bridgeName (\"bridge-LAN\" . \$i)\n\
:local poolName (\"pool-LAN\" . \$i)\n\
:put \"   -> Creating DHCP for \$bridgeName (Subnet: \$networkAddr, Range: \$poolRange, Lease: 4h)\"\n\
/ip pool add name=\$poolName ranges=\$poolRange\n\
/ip dhcp-server add address-pool=\$poolName interface=\$bridgeName name=(\"dhcp-LAN\" . \$i) lease-time=4h authoritative=yes disabled=no\n\
/ip dhcp-server network add address=\$networkAddr gateway=\$lanIp dns-server=\$lanIp comment=(\"Network for LAN\" . \$i)\n\
}\n\
:put \"[7/12] High-Density Conntrack, ARP, Forward Firewall (with FastTrack) & NAT...\"\n\
:do { /ip settings set max-neighbor-entries=\$maxNeigh arp-timeout=5m allow-fast-path=yes } on-error={}\n\
:do {\n\
/ip firewall connection tracking set tcp-established-timeout=2h \\\n\
udp-timeout=20s udp-stream-timeout=2m\n\
} on-error={}\n\
:for i from=1 to=\$lanCount do={\n\
/ip firewall address-list add address=(\$UserConfig->(\"lan\" . \$i . \"_cidr\")) list=lan_subnets comment=(\"Subnet LAN\" . \$i)\n\
}\n\
/ip firewall filter add action=fasttrack-connection chain=forward comment=\"FastTrack established & related\" connection-state=established,related\n\
:execute \"/ip firewall filter set [find where action=\\\"fasttrack-connection\\\"] hw-offload=yes\"\n\
/ip firewall filter add action=accept chain=forward comment=\"established, related, untracked\" connection-state=established,related,untracked\n\
/ip firewall filter add action=drop chain=forward comment=\"invalid\" connection-state=invalid\n\
/ip firewall filter add action=drop chain=forward comment=\"Isolate LANs from each other (place shared device accept rules above)\" in-interface-list=LAN out-interface-list=LAN\n\
/ip firewall filter add action=drop chain=forward comment=\"ALL new not dstnat'ed from WAN\" connection-nat-state=!dstnat connection-state=new in-interface-list=WAN\n\
/ip firewall nat add action=masquerade chain=srcnat out-interface-list=WAN\n\
:put \"[8/12] Scripts (Fail-Open Route Manager & Live ISP Dashboard)...\"\n\
:put \"   -> Core runtime scripts verified (clear_conn, isp_status_update, isp_led_check, isp_beep_check).\"\n\
:put \"[9/12] Netwatch (pfSense-style Continuous Loss/RTT Probe) & Dashboard Scheduler...\"\n\
:global IspStats [:toarray \"\"]\n\
:for i from=1 to=\$wanCount do={\n\
:local host (\$checkHosts->(\$i - 1))\n\
:local ispLabel (\$UserConfig->(\"wan\" . \$i . \"_label\"))\n\
:local stDelay ((4 + (\$i * 2)) . \"s\")\n\
:if (\$i = 1) do={ :global \"WAN1_Status\" (\"[\" . \$ispLabel . \"] INITIALIZING...\") }\n\
:if (\$i = 2) do={ :global \"WAN2_Status\" (\"[\" . \$ispLabel . \"] INITIALIZING...\") }\n\
:if (\$i = 3) do={ :global \"WAN3_Status\" (\"[\" . \$ispLabel . \"] INITIALIZING...\") }\n\
:if (\$i = 4) do={ :global \"WAN4_Status\" (\"[\" . \$ispLabel . \"] INITIALIZING...\") }\n\
/tool netwatch add comment=\$ispLabel host=\$host type=icmp \\\n\
interval=10s startup-delay=\$stDelay packet-count=20 packet-interval=450ms timeout=1s \\\n\
thr-loss-percent=30% thr-avg=500ms thr-max=2s thr-jitter=2s thr-stdev=1s \\\n\
down-script=\"/system script run clear_conn;\" \\\n\
up-script=\"/system script run clear_conn;\"\n\
}\n\
/system scheduler add name=\"isp_status_dashboard\" interval=10s start-time=startup policy=read,write,policy,test \\\n\
comment=\"Updates live WAN1_Status..WAN4_Status in Environment (RAM only) + Fail-Open route watchdog\" \\\n\
on-event=\"/system script run isp_status_update\"\n\
:put \"[10/12] LED & Beeper Status Monitors, System Clock/NTP...\"\n\
:do {\n\
:if ([:len [/system leds find where leds~\"user-led\"]] = 0) do={\n\
/system leds add leds=user-led type=on disabled=no\n\
} else={\n\
:local existingLed ([/system leds find where leds~\"user-led\"]->0)\n\
/system leds set \$existingLed type=on disabled=no\n\
}\n\
} on-error={}\n\
:if ([:len [/system leds find where leds~\"user-led\"]] > 0) do={\n\
/system scheduler add name=\"isp_led_monitor\" interval=10s start-time=startup comment=(\"Visual status monitor for \" . \$wanCount . \" WANs\") \\\n\
on-event=\"/system script run isp_led_check\"\n\
:put \"   -> 'user-led' detected! Scheduler 'isp_led_monitor' (every 10s) created for \$wanCount WAN(s).\"\n\
} else={\n\
:put \"   -> No 'user-led' found on this MikroTik model. Skipping LED monitor.\"\n\
}\n\
:local beepDis \"yes\"\n\
:if (\$enableBeeper = \"yes\") do={ :set beepDis \"no\" }\n\
/system scheduler add name=\"isp_beep_monitor\" interval=5s start-time=startup policy=read,write,policy,test \\\n\
disabled=\$beepDis comment=\"Audible WAN Down/Up beeper alerts (Disable/Enable here anytime to mute/unmute)\" \\\n\
on-event=\"/system script run isp_beep_check\"\n\
:if (\$enableBeeper = \"yes\") do={\n\
:put \"   -> Audible WAN beeper alerts enabled! Scheduler 'isp_beep_monitor' (every 5s) active.\"\n\
} else={\n\
:put \"   -> Audible WAN beeper alerts disabled (scheduler 'isp_beep_monitor' created in disabled state).\"\n\
}\n\
/system clock set time-zone-name=Europe/Kyiv\n\
/system ntp client set enabled=yes\n\
:do {\n\
/system ntp client servers add address=0.pool.ntp.org\n\
/system ntp client servers add address=1.pool.ntp.org\n\
/system ntp client servers add address=2.pool.ntp.org\n\
/system ntp client servers add address=3.pool.ntp.org\n\
} on-error={}\n\
:do {/ip neighbor discovery-settings set discover-interface-list=!WAN} on-error={}\n\
:put \"[11/12] Configuring Tools -> Graphing (RAM-only Monitoring)...\"\n\
:if (\$enableGraphing = \"yes\") do={\n\
:local graphAllow (\$UserConfig->(\"lan1_cidr\"))\n\
:do { /tool graphing set store-every=24hours } on-error={}\n\
:do { /tool graphing resource add allow-address=\$graphAllow store-on-disk=no } on-error={}\n\
:foreach wMem in=[/interface list member find where list=\"WAN\"] do={\n\
:local wIf [/interface list member get \$wMem interface]\n\
:do { /tool graphing interface add interface=\$wIf allow-address=\$graphAllow store-on-disk=no } on-error={}\n\
}\n\
:for l from=1 to=\$lanCount do={\n\
:do { /tool graphing interface add interface=(\"bridge-LAN\" . \$l) allow-address=\$graphAllow store-on-disk=no } on-error={}\n\
}\n\
:put \"   -> RAM-only Graphing enabled (CPU/RAM, WAN interfaces & LAN bridges; store-on-disk=no, allow-address=\$graphAllow).\"\n\
} else={\n\
:put \"   -> Tools -> Graphing skipped (disabled by user).\"\n\
}\n\
:put \"\\n===============================================================================================\"\n\
:put \"                      ALMOST DONE! REVIEW FINAL NOTES BEFORE PORT ATTACHMENT\"\n\
:put \"===============================================================================================\"\n\
:if (\$adminMode = \"replace_admin\") do={\n\
:put (\"  - Default 'admin' user will now be REMOVED. Active administrator: '\" . \$adminUser . \"'\")\n\
:put (\"  - IMPORTANT: Reconnect to Winbox/SSH using login '\" . \$adminUser . \"' and your new password!\")\n\
}\n\
:if (\$adminMode = \"update_user\") do={\n\
:put (\"  - IMPORTANT: Reconnect to Winbox/SSH using login '\" . \$adminUser . \"' and your new password!\")\n\
}\n\
:put \"  - Live ISP Dashboard: Winbox -> System -> Scripts -> Environment (WAN1_Status..WAN4_Status).\"\n\
:if (\$enableGraphing = \"yes\") do={\n\
:put \"  - Resource & WAN Graphs (RAM-only): Winbox -> Tools -> Graphing.\"\n\
}\n\
:put \"  - Audible Beeper Alerts: mute/unmute anytime in Winbox -> System -> Scheduler -> isp_beep_monitor.\"\n\
:put \"  - Wi-Fi / SFP LAN ports: add them manually to Bridge -> Ports if needed.\"\n\
:put \"  - Support / Contact on Signal: yurapolskoy.01\"\n\
:put \"\\n*** GLORY TO UKRAINE! ***\"\n\
:put \"===============================================================================================\"\n\
:put \"\\n[12/12] FINAL STEP: Attach Ethernet ports to LAN bridges & finalize security.\"\n\
:put \"WARNING: After pressing [Enter], your Winbox connection will likely DISCONNECT!\"\n\
:put \"         Wait 3-5 seconds, refresh Neighbors in Winbox, and log in with your new credentials.\"\n\
:put \"\\nPress [Enter] to apply port assignments and finish setup:\"\n\
:local dummyEnter [/terminal ask]\n\
:local finalCmd \":delay 500ms;\"\n\
:for p from=1 to=24 do={\n\
:local pName (\"ether\" . \$p)\n\
:local targetLan (\$UserConfig->(\"port_\" . \$pName))\n\
:if ([:typeof \$targetLan] = \"num\" && \$targetLan >= 1 && \$targetLan <= \$lanCount) do={\n\
:if ([:len [/interface find where name=\$pName]] > 0) do={\n\
:set finalCmd (\$finalCmd . \" :do { /interface bridge port add bridge=\\\"bridge-LAN\" . \$targetLan . \"\\\" interface=\\\"\" . \$pName . \"\\\" comment=\\\"LAN\" . \$targetLan . \"\\\" } on-error={};\")\n\
:if ([/interface get [find name=\$pName] comment] = \"\") do={\n\
:set finalCmd (\$finalCmd . \" :do { /interface set [find name=\\\"\" . \$pName . \"\\\"] comment=\\\"LAN\" . \$targetLan . \"\\\" } on-error={};\")\n\
}\n\
}\n\
}\n\
}\n\
:if (\$adminMode = \"replace_admin\") do={\n\
:set finalCmd (\$finalCmd . \" :if ([:len [/user find where name=\\\"\" . \$adminUser . \"\\\" and group=\\\"full\\\" and !disabled]] > 0) do={ :do { /user remove [find name=\\\"admin\\\"] } on-error={} };\")\n\
}\n\
:set finalCmd (\$finalCmd . \" :do { /ip firewall filter remove [find comment=\\\"TEMP_MAC_WINBOX_SETUP\\\"] } on-error={};\")\n\
:set UserConfig [:toarray \"\"]\n\
:do { /system script environment remove [find name=\"UserConfig\"] } on-error={}\n\
:put \"\\nApplying LAN bridge ports in background... Configuration complete! Reconnect via Winbox in 3-5 seconds.\"\n\
:execute \$finalCmd"
