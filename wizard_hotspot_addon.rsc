# Guest Hotspot & One-Time 8-Digit Voucher Add-on Wizard for RouterOS v7.19+
# Designed as a non-destructive companion module for wizard_multiwan_fasttrack.rsc
# By Yurii Polskoi & Gemini

# 1. First configure your router (WANs & LAN bridges) using wizard_multiwan_fasttrack.rsc.
# 2. Upload this file (wizard_hotspot_addon.rsc) to MikroTik via Winbox -> Files.
# 3. Open New Terminal and import: /import file-name=wizard_hotspot_addon.rsc
# 4. Run interactive Hotspot setup: /system/script/run hotspot-setup
# 5. Download printable vouchers (.html cards & .txt) in Winbox -> Files (flash/hotspot_vouchers.html or hotspot_vouchers.html).
# 6. Generate new voucher batches anytime later: /system/script/run hotspot-gen-vouchers
# 7. Remove Hotspot from a bridge anytime: /system/script/run hotspot-remove

#----------------------------------------------------------------

# 1. Спочатку налаштуйте роутер (WAN та LAN-бриджі) базовим візардом wizard_multiwan_fasttrack.rsc.
# 2. Завантажте цей файл (wizard_hotspot_addon.rsc) на MikroTik через Winbox -> Files.
# 3. Відкрийте New Terminal та виконайте імпорт: /import file-name=wizard_hotspot_addon.rsc
# 4. Запустіть майстер налаштування Hotspot: /system/script/run hotspot-setup
# 5. Завантажте готові картки для друку (.html та .txt) у Winbox -> Files (flash/hotspot_vouchers.html або hotspot_vouchers.html).
# 6. Для генерації нових партій ваучерів у будь-який час: /system/script/run hotspot-gen-vouchers
# 7. Для повного видалення Hotspot із бриджа: /system/script/run hotspot-remove

# По всім питанням звертайтеся в Signal: yurapolskoy.01
# !!!СЛАВА УКРАЇНІ!!!

:do { /system script remove [find name="hotspot_voucher_cleanup"] } on-error={}
:do { /system script remove [find name="hotspot-gen-vouchers"] } on-error={}
:do { /system script remove [find name="hotspot-remove"] } on-error={}
:do { /system script remove [find name="hotspot-setup"] } on-error={}
/system script add dont-require-permissions=no name=hotspot_voucher_cleanup owner=admin policy=read,write,policy,test source=":if ([:len [/system/script/job/find where script=\"hotspot_voucher_cleanup\"]] <= 1) do={\n\
:local nowStr [:tostr [:timestamp]]\n\
:local dotP [:find \$nowStr \".\"]\n\
:if ([:typeof \$dotP] = \"num\") do={ :set nowStr [:pick \$nowStr 0 \$dotP] }\n\
:local now [:totime \$nowStr]\n\
:local minNtp [:totime \"2600w\"]\n\
:if (\$now >= \$minNtp) do={\n\
:local dStr ([:tostr [/system clock get date]] . \" \" . [:pick [:tostr [/system clock get time]] 0 5])\n\
:local holdTime [:totime \"1d\"]\n\
:foreach uId in=[/ip hotspot user find where comment~\"^VCH[|](WAIT|ACT|EXPIRED)[|]\"] do={\n\
:local cmt \"\"\n\
:local uName \"\"\n\
:local uMac \"\"\n\
:do {\n\
:set cmt [:tostr [/ip hotspot user get \$uId comment]]\n\
:set uName [:tostr [/ip hotspot user get \$uId name]]\n\
:set uMac [:tostr [/ip hotspot user get \$uId mac-address]]\n\
} on-error={}\n\
:if ([:len \$cmt] > 4) do={\n\
:local rest [:pick \$cmt 4 [:len \$cmt]]\n\
:local p1 [:find \$rest \"|\"]\n\
:if ([:typeof \$p1] = \"num\") do={\n\
:local st [:pick \$rest 0 \$p1]\n\
:local rest2 [:pick \$rest (\$p1 + 1) [:len \$rest]]\n\
:local p2 [:find \$rest2 \"|\"]\n\
:local tVal \$rest2\n\
:if ([:typeof \$p2] = \"num\") do={ :set tVal [:pick \$rest2 0 \$p2] }\n\
:if (\$st = \"WAIT\") do={\n\
:local dur [:totime \$tVal]\n\
:if ([:typeof \$dur] = \"time\") do={\n\
:local used [:totime \"0s\"]\n\
:do { :set used [/ip hotspot user get \$uId uptime] } on-error={}\n\
:if ([:typeof \$used] != \"time\") do={ :set used [:totime \"0s\"] }\n\
:local exp \$now\n\
:if (\$dur > \$used) do={\n\
:set exp (\$now + (\$dur - \$used))\n\
}\n\
:do { /ip hotspot user set \$uId comment=(\"VCH|ACT|\" . [:tostr \$exp] . \"|dur=\" . \$tVal . \",ntp-synced=\" . \$dStr) } on-error={}\n\
}\n\
}\n\
:if (\$st = \"ACT\") do={\n\
:local exp [:totime \$tVal]\n\
:if ([:typeof \$exp] = \"time\" && \$now >= \$exp) do={\n\
:local delAt (\$now + \$holdTime)\n\
:do { /ip hotspot cookie remove [find where user=\$uName] } on-error={}\n\
:do { /ip hotspot active remove [find where user=\$uName] } on-error={}\n\
:do { /ip hotspot user set \$uId disabled=yes comment=(\"VCH|EXPIRED|\" . [:tostr \$delAt] . \"|expired=\" . \$dStr) } on-error={}\n\
:log info (\"Hotspot voucher \" . \$uName . \" (MAC \" . \$uMac . \") expired -> disabled for 24h before auto-removal\")\n\
}\n\
}\n\
:if (\$st = \"EXPIRED\") do={\n\
:local delAt [:totime \$tVal]\n\
:if ([:typeof \$delAt] = \"time\" && \$now >= \$delAt) do={\n\
:do { /ip hotspot cookie remove [find where user=\$uName] } on-error={}\n\
:do { /ip hotspot active remove [find where user=\$uName] } on-error={}\n\
:do { /ip hotspot user remove \$uId } on-error={}\n\
:log info (\"Hotspot voucher \" . \$uName . \" removed after 24h expired retention\")\n\
}\n\
}\n\
}\n\
}\n\
}\n\
}\n\
}"
/system script add dont-require-permissions=no name=hotspot-gen-vouchers owner=admin policy=ftp,reboot,read,write,policy,test,password,sniff,sensitive,romon source=":put \"\\n-----------------------------------------------------------------------------------------------\"\n\
:put \"--------------------- MikroTik Guest Hotspot - 8-Digit Voucher Generator ----------------------\"\n\
:put \"-----------------------------------------------------------------------------------------------\"\n\
:put \"Tip: Press Ctrl + C at any prompt to cancel safely without changes.\\n\"\n\
:local hsIds [/ip hotspot find]\n\
:if ([:len \$hsIds] = 0) do={\n\
:put \"Error: No Hotspot server is configured yet!\"\n\
:error \"Run '/system/script/run hotspot-setup' first to configure a Guest Hotspot bridge.\"\n\
}\n\
:local selHsId (\$hsIds->0)\n\
:if ([:len \$hsIds] > 1) do={\n\
:put \"Configured Hotspot servers:\"\n\
:local idx 1\n\
:foreach h in=\$hsIds do={\n\
:put (\"  [\" . \$idx . \"] \" . [/ip hotspot get \$h name] . \" (interface: \" . [/ip hotspot get \$h interface] . \")\")\n\
:set idx (\$idx + 1)\n\
}\n\
:local pick 0\n\
:while (\$pick < 1 || \$pick > [:len \$hsIds]) do={\n\
:put (\"\\nSelect Hotspot server number (1-\" . [:len \$hsIds] . \"):\")\n\
:local rawP [:tonum [/terminal ask]]\n\
:if ([:typeof \$rawP] = \"num\") do={ :set pick \$rawP }\n\
:if (\$pick < 1 || \$pick > [:len \$hsIds]) do={\n\
:put \"Error: Invalid selection!\"\n\
}\n\
}\n\
:set selHsId (\$hsIds->(\$pick - 1))\n\
}\n\
:local hsName [/ip hotspot get \$selHsId name]\n\
:local hsBridge [/ip hotspot get \$selHsId interface]\n\
:local hsTag \$hsBridge\n\
:if (\$hsBridge ~ \"^bridge-\") do={ :set hsTag [:pick \$hsBridge 7 [:len \$hsBridge]] }\n\
:local portalTitle \"Guest Wi-Fi\"\n\
:do {\n\
:local hProf [/ip hotspot get \$selHsId profile]\n\
:local hDir [/ip hotspot profile get [find where name=\$hProf] html-directory]\n\
:local hRaw [/file get [find where name=(\$hDir . \"/login.html\")] contents]\n\
:local t1 [:find \$hRaw \"<title>\"]\n\
:local t2 [:find \$hRaw \"</title>\"]\n\
:if ([:typeof \$t1] = \"num\" && [:typeof \$t2] = \"num\" && \$t2 > (\$t1 + 7)) do={\n\
:local cand [:pick \$hRaw (\$t1 + 7) \$t2]\n\
:if ([:len \$cand] > 0 && [:len \$cand] <= 40 && (\$cand ~ \"^[A-Za-z0-9 _.,!@#&()+/-]+\\\$\")) do={\n\
:set portalTitle \$cand\n\
}\n\
}\n\
} on-error={}\n\
:local uProfName (\"vch-\" . \$hsTag)\n\
:if ([:len [/ip hotspot user profile find where name=\$uProfName]] = 0) do={\n\
:local pList [/ip hotspot user profile find where name~\"^vch-\"]\n\
:if ([:len \$pList] > 0) do={\n\
:set uProfName [/ip hotspot user profile get (\$pList->0) name]\n\
} else={\n\
:set uProfName \"default\"\n\
}\n\
}\n\
:local rateLim \"\"\n\
:do { :set rateLim [:tostr [/ip hotspot user profile get [find where name=\$uProfName] rate-limit]] } on-error={}\n\
:local rateDesc \"Unlimited\"\n\
:if ([:len \$rateLim] > 0) do={ :set rateDesc (\$rateLim . \" (Upload/Download)\") }\n\
:local cntNew [:len [/ip hotspot user find where comment~\"^VCH[|]NEW[|]\"]]\n\
:local cntAct [:len [/ip hotspot user find where comment~\"^VCH[|](ACT|WAIT)[|]\"]]\n\
:local cntExp [:len [/ip hotspot user find where comment~\"^VCH[|]EXPIRED[|]\"]]\n\
:put (\"Selected Hotspot: \" . \$hsName . \" on \" . \$hsBridge . \" | Title: '\" . \$portalTitle . \"' | Profile: \" . \$uProfName)\n\
:put (\"Current Speed Limit: \" . \$rateDesc)\n\
:put (\"Current Vouchers in DB -> Unused (NEW): \" . \$cntNew . \" | Active: \" . \$cntAct . \" | Expired (24h hold): \" . \$cntExp)\n\
:local cleanMode \"keep\"\n\
:if ((\$cntNew + \$cntExp) > 0) do={\n\
:set cleanMode \"\"\n\
:while (\$cleanMode != \"keep\" && \$cleanMode != \"expired\" && \$cleanMode != \"replace\") do={\n\
:put \"\\nExisting vouchers handling:\"\n\
:put \"  - 'keep'    : Keep all existing vouchers and add new batch\"\n\
:put \"  - 'expired' : Delete EXPIRED vouchers now, keep unused & active\"\n\
:put \"  - 'replace' : Delete all UNUSED (NEW) & EXPIRED vouchers (active guests stay connected)\"\n\
:put \"Choose option (keep/expired/replace) [press Enter for 'keep']:\"\n\
:local rawCm [/terminal ask]\n\
:if ([:len \$rawCm] = 0) do={ :set rawCm \"keep\" }\n\
:set cleanMode \$rawCm\n\
:if (\$cleanMode != \"keep\" && \$cleanMode != \"expired\" && \$cleanMode != \"replace\") do={\n\
:put \"Error: Please type 'keep', 'expired', or 'replace'!\"\n\
}\n\
}\n\
}\n\
:local changeSpeed false\n\
:local newDlMbps 0\n\
:local newUlMbps 0\n\
:local validDl false\n\
:while (\$validDl = false) do={\n\
:put (\"\\nEnter per-client DOWNLOAD speed limit in Mbps (1-1000, 0 for unlimited, or press Enter to keep [\" . \$rateDesc . \"]):\")\n\
:local rawDl [/terminal ask]\n\
:if ([:len \$rawDl] = 0) do={\n\
:set changeSpeed false\n\
:set validDl true\n\
} else={\n\
:if (\$rawDl ~ \"^[0-9]+\\\$\") do={\n\
:local nDl [:tonum \$rawDl]\n\
:if ([:typeof \$nDl] = \"num\" && \$nDl >= 0 && \$nDl <= 1000) do={\n\
:set newDlMbps \$nDl\n\
:set changeSpeed true\n\
:set validDl true\n\
}\n\
}\n\
:if (!\$validDl) do={\n\
:put \"Error: Enter an integer from 0 to 1000 (or press Enter to keep current limit)!\"\n\
}\n\
}\n\
}\n\
:if (\$changeSpeed) do={\n\
:if (\$newDlMbps = 0) do={\n\
:do { /ip hotspot user profile unset [find where name=\$uProfName] rate-limit } on-error={}\n\
:set rateLim \"\"\n\
:set rateDesc \"Unlimited\"\n\
:put (\"   -> Updated profile '\" . \$uProfName . \"' speed limit to: Unlimited\")\n\
} else={\n\
:local validUl false\n\
:while (\$validUl = false) do={\n\
:put (\"Enter per-client UPLOAD speed limit in Mbps (1-1000, or press Enter for symmetric \" . \$newDlMbps . \" Mbps):\")\n\
:local rawUl [/terminal ask]\n\
:if ([:len \$rawUl] = 0) do={\n\
:set newUlMbps \$newDlMbps\n\
:set validUl true\n\
} else={\n\
:if (\$rawUl ~ \"^[0-9]+\\\$\") do={\n\
:local nUl [:tonum \$rawUl]\n\
:if ([:typeof \$nUl] = \"num\" && \$nUl >= 1 && \$nUl <= 1000) do={\n\
:set newUlMbps \$nUl\n\
:set validUl true\n\
}\n\
}\n\
}\n\
:if (!\$validUl) do={\n\
:put \"Error: Enter an integer from 1 to 1000 (or press Enter)!\"\n\
}\n\
}\n\
:set rateLim (\$newUlMbps . \"M/\" . \$newDlMbps . \"M\")\n\
:do { /ip hotspot user profile set [find where name=\$uProfName] rate-limit=\$rateLim } on-error={}\n\
:set rateDesc (\$newDlMbps . \" Mbps Down / \" . \$newUlMbps . \" Mbps Up (\" . \$rateLim . \")\")\n\
:put (\"   -> Updated profile '\" . \$uProfName . \"' speed limit to: \" . \$rateDesc)\n\
}\n\
}\n\
:local vchDur \"\"\n\
:local validDur false\n\
:while (\$validDur = false) do={\n\
:put \"\\nEnter voucher validity duration from FIRST login (e.g., 24h, 4h, 7d, 30m, or hours number; press Enter for 24h):\"\n\
:local rawDur [/terminal ask]\n\
:if ([:len \$rawDur] = 0) do={ :set rawDur \"24h\" }\n\
:if (\$rawDur ~ \"^[0-9]+\\\$\") do={ :set rawDur (\$rawDur . \"h\") }\n\
:if (\$rawDur ~ \"^[0-9]+(m|h|d)\\\$\") do={\n\
:local tTest [:totime \$rawDur]\n\
:if ([:typeof \$tTest] = \"time\" && \$tTest >= [:totime \"1m\"] && \$tTest <= [:totime \"365d\"]) do={\n\
:set vchDur \$rawDur\n\
:set validDur true\n\
}\n\
}\n\
:if (!\$validDur) do={\n\
:put \"Error: Enter a valid duration between 1m and 365d (examples: 30m, 4h, 24h, 3d, 7d)!\"\n\
}\n\
}\n\
:local vchCount 0\n\
:while (\$vchCount < 1 || \$vchCount > 200) do={\n\
:put \"\\nEnter number of 8-digit vouchers to generate (1-200, press Enter for 24 = 1 A4 page):\"\n\
:local askCnt [/terminal ask]\n\
:if ([:len \$askCnt] = 0) do={ :set askCnt \"24\" }\n\
:local rawCnt [:tonum \$askCnt]\n\
:if ([:typeof \$rawCnt] = \"num\") do={ :set vchCount \$rawCnt }\n\
:if (\$vchCount < 1 || \$vchCount > 200) do={\n\
:put \"Error: Please enter a number from 1 to 200!\"\n\
}\n\
}\n\
:local showTerm \"\"\n\
:while (\$showTerm != \"yes\" && \$showTerm != \"no\") do={\n\
:put \"\\nAlso print generated voucher codes in this terminal window\? (yes/no) [press Enter for 'no']:\"\n\
:local rawSt [/terminal ask]\n\
:if ([:len \$rawSt] = 0) do={ :set rawSt \"no\" }\n\
:set showTerm \$rawSt\n\
:if (\$showTerm != \"yes\" && \$showTerm != \"no\") do={\n\
:put \"Error: Please answer 'yes' or 'no'!\"\n\
}\n\
}\n\
:if (\$cleanMode = \"expired\") do={\n\
:do { /ip hotspot user remove [find where comment~\"^VCH[|]EXPIRED[|]\"] } on-error={}\n\
:put \"   -> Removed EXPIRED vouchers.\"\n\
}\n\
:if (\$cleanMode = \"replace\") do={\n\
:do { /ip hotspot user remove [find where comment~\"^VCH[|](NEW|EXPIRED)[|]\"] } on-error={}\n\
:put \"   -> Removed all unused (NEW) and EXPIRED vouchers.\"\n\
}\n\
:local dateNow [:tostr [/system clock get date]]\n\
:local timeNow [:pick [:tostr [/system clock get time]] 0 8]\n\
:local durTime [:totime \$vchDur]\n\
:local hasFlash ([:len [/file find where name=\"flash\"]] > 0)\n\
:local prefix \"\"\n\
:if (\$hasFlash) do={ :set prefix \"flash/\" }\n\
:local txtPath (\$prefix . \"hotspot_vouchers.txt\")\n\
:local txtPathNoExt (\$prefix . \"hotspot_vouchers\")\n\
:local htmlPath (\$prefix . \"hotspot_vouchers.html\")\n\
:local txtOut (\"============================================================\\r\\n\" \\\n\
. \" MIKROTIK GUEST HOTSPOT - ONE-TIME VOUCHERS (1 CODE = 1 DEV)\\r\\n\" \\\n\
. \" Portal: \" . \$portalTitle . \" (\" . \$hsBridge . \") | Validity: \" . \$vchDur . \" from first login\\r\\n\" \\\n\
. \" Speed:  \" . \$rateDesc . \"\\r\\n\" \\\n\
. \" Batch:  \" . \$dateNow . \" \" . \$timeNow . \" | Count: \" . \$vchCount . \" codes\\r\\n\" \\\n\
. \"============================================================\\r\\n\\r\\n\")\n\
:local htmlCells \"\"\n\
:local rowLine \"\"\n\
:local colCnt 0\n\
:local genDone 0\n\
:while (\$genDone < \$vchCount) do={\n\
:local code [:tostr [:rndnum from=10000000 to=99999999]]\n\
:if ([:len [/ip hotspot user find where name=\$code]] = 0) do={\n\
/ip hotspot user add server=\$hsName name=\$code password=\$code profile=\$uProfName \\\n\
limit-uptime=\$durTime comment=(\"VCH|NEW|\" . \$vchDur . \"|batch=\" . \$dateNow)\n\
:local cFmt ([:pick \$code 0 4] . \" \" . [:pick \$code 4 8])\n\
:set htmlCells (\$htmlCells . \"<p>\" . \$cFmt . \"</p>\")\n\
:set rowLine (\$rowLine . \"  \" . \$code)\n\
:set colCnt (\$colCnt + 1)\n\
:set genDone (\$genDone + 1)\n\
:if (\$colCnt = 5 || \$genDone = \$vchCount) do={\n\
:set txtOut (\$txtOut . \$rowLine . \"\\r\\n\")\n\
:set rowLine \"\"\n\
:set colCnt 0\n\
}\n\
}\n\
}\n\
:local htmlOut (\"<!DOCTYPE html><html lang='uk'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>\" . \$portalTitle . \" - Vouchers</title><style>*{box-sizing:border-box;margin:0;padding:0}body{font:13px/1.35 system-ui,-apple-system,'Segoe UI',Roboto,Arial,sans-serif;background:#f1f5f9;color:#0f172a;padding:18px}.h,.g{max-width:920px;margin:0 auto}.h{background:#fff;border:1px solid #cbd5e1;border-radius:10px;padding:14px 18px;margin-bottom:16px;display:flex;justify-content:space-between;align-items:center;gap:12px}h1{font-size:18px;margin-bottom:3px}.h span{color:#475569;font-size:12.5px}button{background:#2563eb;color:#fff;border:0;border-radius:8px;padding:10px 18px;font:600 14px system-ui,sans-serif;cursor:pointer;white-space:nowrap}button:hover{background:#1d4ed8}.g{display:grid;grid-template-columns:repeat(3,1fr);gap:12px;counter-reset:v}p{background:#fff;border:1.5px dashed #64748b;border-radius:10px;padding:14px 10px;text-align:center;font:700 27px/1.3 Consolas,'Cascadia Mono','SF Mono','Liberation Mono','DejaVu Sans Mono','Courier New',monospace;font-variant-numeric:tabular-nums;letter-spacing:2.5px;color:#0f172a;break-inside:avoid;page-break-inside:avoid}p::before,p::after{display:block;font:600 11.5px/1.25 system-ui,-apple-system,'Segoe UI',Arial,sans-serif;letter-spacing:0;color:#475569}p::before{counter-increment:v;content:'#' counter(v) '  |  \" . \$portalTitle . \"';margin-bottom:6px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}p::after{content:'Термін дії: \" . \$vchDur . \"  |  1 пристрій';font-weight:400;color:#64748b;margin-top:6px}@media(max-width:680px){.g{grid-template-columns:repeat(2,1fr)}p{font-size:23px}}@media(max-width:440px){.g{grid-template-columns:1fr}.h{flex-direction:column;align-items:stretch}}@media print{@page{size:A4;margin:10mm}body{background:#fff;padding:0}button{display:none}.h{border:0;border-bottom:1.5px solid #94a3b8;border-radius:0;padding:0 0 8px;margin-bottom:10px}.g{gap:8px;grid-template-columns:repeat(3,1fr)}p{border-color:#334155;font-size:22pt;padding:11px 8px}}</style></head><body><div class='h'><div><h1>\" . \$portalTitle . \" — Коди доступу (\" . \$vchCount . \" шт.)</h1><span>Мережа: \" . \$hsBridge . \" &bull; Дійсний: \" . \$vchDur . \" з 1-го входу &bull; Швидкість: \" . \$rateDesc . \" &bull; Партія: \" . \$dateNow . \" \" . \$timeNow . \"</span></div><button onclick='window.print()'>Роздрукувати / Print</button></div><div class='g'>\" . \$htmlCells . \"</div></body></html>\")\n\
:do { /file remove [find where name=\$txtPath] } on-error={}\n\
:do { /file remove [find where name=\$htmlPath] } on-error={}\n\
:local wroteTxt false\n\
:local wroteHtml false\n\
:do {\n\
/file add name=\$txtPath contents=\$txtOut\n\
:set wroteTxt true\n\
} on-error={}\n\
:if (!\$wroteTxt) do={\n\
:do {\n\
/file print file=\$txtPathNoExt where name=\"\"\n\
:delay 1500ms\n\
/file set [find where name=\$txtPath] contents=\$txtOut\n\
:set wroteTxt true\n\
} on-error={}\n\
}\n\
:do {\n\
/file add name=\$htmlPath contents=\$htmlOut\n\
:set wroteHtml true\n\
} on-error={}\n\
:put \"\\n===============================================================================================\"\n\
:put (\"SUCCESS: Generated \" . \$vchCount . \" one-time 8-digit vouchers (valid \" . \$vchDur . \" from first login).\")\n\
:if (\$wroteHtml) do={\n\
:put (\"  - Printable HTML Cards : Winbox -> Files -> \" . \$htmlPath)\n\
}\n\
:if (\$wroteTxt) do={\n\
:put (\"  - Plain-Text List      : Winbox -> Files -> \" . \$txtPath)\n\
} else={\n\
:put \"Warning: Could not save .txt file to disk; copy codes from terminal below:\"\n\
:set showTerm \"yes\"\n\
}\n\
:put \"===============================================================================================\"\n\
:if (\$showTerm = \"yes\") do={\n\
:put (\"\\n\" . \$txtOut)\n\
}"
/system script add dont-require-permissions=no name=hotspot-remove owner=admin policy=ftp,reboot,read,write,policy,test,password,sniff,sensitive,romon source=":put \"\\n-----------------------------------------------------------------------------------------------\"\n\
:put \"------------------------ Remove Guest Hotspot from a LAN Bridge -------------------------------\"\n\
:put \"-----------------------------------------------------------------------------------------------\"\n\
:local hsIds [/ip hotspot find]\n\
:if ([:len \$hsIds] = 0) do={\n\
:put \"No active Hotspot servers found on this router.\"\n\
:local orphanFiles [/file find where (name~\"^(flash/)\?hotspot\")]\n\
:if ([:len \$orphanFiles] > 0) do={\n\
:put (\"Found \" . [:len \$orphanFiles] . \" leftover hotspot* file(s)/folder(s) on storage. Remove them now\? (yes/no):\")\n\
:if ([/terminal ask] = \"yes\") do={\n\
:do { /file remove [find where (name~\"^(flash/)\?hotspot\" and type!=\"directory\")] } on-error={}\n\
:delay 300ms\n\
:do { /file remove [find where (name~\"^(flash/)\?hotspot\")] } on-error={}\n\
:delay 300ms\n\
:do { /file remove [find where (name~\"^(flash/)\?hotspot\")] } on-error={}\n\
:put \"   -> Removed leftover hotspot* files and directories.\"\n\
}\n\
}\n\
} else={\n\
:put \"Configured Hotspot servers:\"\n\
:local idx 1\n\
:foreach h in=\$hsIds do={\n\
:put (\"  [\" . \$idx . \"] \" . [/ip hotspot get \$h name] . \" (interface: \" . [/ip hotspot get \$h interface] . \")\")\n\
:set idx (\$idx + 1)\n\
}\n\
:local pick 0\n\
:while (\$pick < 1 || \$pick > [:len \$hsIds]) do={\n\
:put (\"\\nSelect Hotspot number to REMOVE (1-\" . [:len \$hsIds] . \", or Ctrl+C to cancel):\")\n\
:local rawP [:tonum [/terminal ask]]\n\
:if ([:typeof \$rawP] = \"num\") do={ :set pick \$rawP }\n\
:if (\$pick < 1 || \$pick > [:len \$hsIds]) do={\n\
:put \"Error: Invalid selection!\"\n\
}\n\
}\n\
:local targetHs (\$hsIds->(\$pick - 1))\n\
:local hsName [/ip hotspot get \$targetHs name]\n\
:local hsBridge [/ip hotspot get \$targetHs interface]\n\
:local hsProf [/ip hotspot get \$targetHs profile]\n\
:local hsHtmlDir \"\"\n\
:do { :set hsHtmlDir [/ip hotspot profile get [find where name=\$hsProf] html-directory] } on-error={}\n\
:local hsTag \$hsBridge\n\
:if (\$hsBridge ~ \"^bridge-\") do={ :set hsTag [:pick \$hsBridge 7 [:len \$hsBridge]] }\n\
:local uProf (\"vch-\" . \$hsTag)\n\
:put (\"\\nConfirm removing Hotspot '\" . \$hsName . \"', its vouchers, and generated hotspot* files from \" . \$hsBridge . \"\? (yes/no):\")\n\
:if ([/terminal ask] = \"yes\") do={\n\
:do { /ip hotspot active remove [find where server=\$hsName] } on-error={}\n\
:do { /ip hotspot user remove [find where (server=\$hsName or profile=\$uProf)] } on-error={}\n\
:do { /ip hotspot cookie remove [find] } on-error={}\n\
:do { /ip hotspot remove [find where name=\$hsName] } on-error={}\n\
:do { /ip hotspot profile remove [find where name=\$hsProf] } on-error={}\n\
:do { /ip hotspot user profile remove [find where name=\$uProf] } on-error={}\n\
:do { /interface list member remove [find where list=\"HOTSPOT\" and interface=\$hsBridge] } on-error={}\n\
:do { /interface bridge filter remove [find where comment=(\"HOTSPOT_ISOLATE_\" . \$hsBridge)] } on-error={}\n\
:do { /ip firewall filter remove [find where comment=(\"HOTSPOT_L3_ISOLATE_\" . \$hsBridge)] } on-error={}\n\
:foreach bp in=[/interface bridge port find where bridge=\$hsBridge] do={\n\
:do { /interface bridge port set \$bp horizon=none } on-error={}\n\
}\n\
:do { /ip dhcp-server set [find where interface=\$hsBridge] lease-time=4h } on-error={}\n\
:if ([:len \$hsHtmlDir] > 0) do={\n\
:do { /file remove [find where (name~(\"^\" . \$hsHtmlDir . \"/\") and type!=\"directory\")] } on-error={}\n\
:delay 200ms\n\
:do { /file remove [find where (name=\$hsHtmlDir or name~(\"^\" . \$hsHtmlDir . \"/\"))] } on-error={}\n\
}\n\
:if ([:len [/ip hotspot find]] = 0) do={\n\
:do { /system scheduler remove [find where name=\"hotspot_voucher_gc\"] } on-error={}\n\
:do { /ip firewall filter remove [find where comment=\"HOTSPOT_ADDON_BLOCK_MGMT\"] } on-error={}\n\
:foreach ft in=[/ip firewall filter find where action=\"fasttrack-connection\" and !dynamic] do={\n\
:do { /ip firewall filter unset \$ft in-interface-list } on-error={}\n\
:do { /ip firewall filter unset \$ft out-interface-list } on-error={}\n\
}\n\
:do { /interface list remove [find where name=\"HOTSPOT\"] } on-error={}\n\
:if ([:len [/interface list find where name=\"LAN\"]] > 0) do={\n\
:do { /tool mac-server set allowed-interface-list=all } on-error={}\n\
:do { /tool mac-server mac-winbox set allowed-interface-list=all } on-error={}\n\
:do { /ip neighbor discovery-settings set discover-interface-list=!WAN } on-error={}\n\
}\n\
:do { /interface list member remove [find where list=\"LAN_TRUSTED\"] } on-error={}\n\
:do { /interface list remove [find where name=\"LAN_TRUSTED\"] } on-error={}\n\
:do { /file remove [find where (name~\"^(flash/)\?hotspot\" and type!=\"directory\")] } on-error={}\n\
:delay 300ms\n\
:do { /file remove [find where (name~\"^(flash/)\?hotspot\")] } on-error={}\n\
:delay 300ms\n\
:do { /file remove [find where (name~\"^(flash/)\?hotspot\")] } on-error={}\n\
:put \"   -> Removed all hotspot* files & directories from storage (flash/ and root).\"\n\
:put \"   -> Restored global FastTrack and removed Hotspot scheduler/firewall rules.\"\n\
} else={\n\
:if ([:len [/interface list find where name=\"LAN_TRUSTED\"]] > 0) do={\n\
:if ([:len [/interface list member find where list=\"LAN_TRUSTED\" and interface=\$hsBridge]] = 0) do={\n\
:do { /interface list member add list=\"LAN_TRUSTED\" interface=\$hsBridge } on-error={}\n\
}\n\
}\n\
:put (\"   -> Removed HTML directory '\" . \$hsHtmlDir . \"' (shared voucher files kept while another Hotspot remains active).\")\n\
}\n\
:put (\"\\nHotspot removed from \" . \$hsBridge . \". Bridge is now a regular FastTracked LAN.\")\n\
} else={\n\
:put \"Cancelled.\"\n\
}\n\
}"
/system script add dont-require-permissions=no name=hotspot-setup owner=admin policy=ftp,reboot,read,write,policy,test,password,sniff,sensitive,romon source=":put \"\\n-----------------------------------------------------------------------------------------------\"\n\
:put \"---------------- Guest Hotspot & One-Time Voucher Add-on Wizard (RouterOS v7) -----------------\"\n\
:put \"-----------------------------------------------------------------------------------------------\"\n\
:put \"\\n*** Welcome to Guest Hotspot Voucher Add-on by Yurii Polskoi & Gemini ***\"\n\
:put \"If this script doesn't work, please contact me on Signal: yurapolskoy.01\"\n\
:put \"\\nNOTE / TIP:\"\n\
:put \"  - Non-destructive add-on: WANs, routing rules, and other LAN bridges remain untouched.\"\n\
:put \"  - No changes are made while answering prompts (press Ctrl + C anytime to abort safely,\"\n\
:put \"    OR type 'retry' on the Configuration Summary screen to re-enter settings).\"\n\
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
:put \"Please update your router to RouterOS v7.19 or newer.\"\n\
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
  :put (\"  Current device-mode : \" . \$devMode . \" (hotspot=\" . [:tostr \$hsAllowed] . \", scheduler=\" . [:tostr \$schedAllowed] . \")\")\n\
  :put \"  RouterOS blocks /ip/hotspot and/or /system/scheduler unless 'advanced' device-mode is active.\"\n\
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
    :error \"Aborted: Switch device-mode to 'advanced' (/system/device-mode/update mode=advanced) before running hotspot-setup.\"\n\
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
    :error \"Run '/system/device-mode/update mode=advanced' manually, physically power-cycle/press button, then re-run hotspot-setup.\"\n\
   }\n\
  }\n\
  :put \"\\n  ACTION REQUIRED TO CONFIRM DEVICE-MODE CHANGE (WITHIN 10 MINUTES):\"\n\
  :put \"    1. Physically press the router's MODE / RESET button once,\"\n\
  :put \"       OR unplug the power cable (PoE/DC) and plug it back in (cold power-cycle).\"\n\
  :put \"    IMPORTANT: A software '/system reboot' WILL CANCEL the device-mode change — do NOT use software reboot!\"\n\
  :put \"    2. Wait for the router to boot up, reconnect via Winbox, and run:\"\n\
  :put \"       /system/script/run hotspot-setup\"\n\
  :put \"===============================================================================================\"\n\
  :error \"Waiting for physical confirmation (button press or power-cycle) to activate 'advanced' device-mode.\"\n\
 }\n\
}\n\
:local brNames [:toarray \"\"]\n\
:local brIps [:toarray \"\"]\n\
:local brCidrs [:toarray \"\"]\n\
:local brDhcps [:toarray \"\"]\n\
:local brPorts [:toarray \"\"]\n\
:local brCnt 0\n\
:foreach bId in=[/interface bridge find where !dynamic] do={\n\
:local bName [/interface bridge get \$bId name]\n\
:local ipIds [/ip address find where interface=\$bName and !dynamic]\n\
:if ([:len \$ipIds] > 0) do={\n\
:local fullAddr [/ip address get (\$ipIds->0) address]\n\
:local netAddr [/ip address get (\$ipIds->0) network]\n\
:local slPos [:find \$fullAddr \"/\"]\n\
:local gwOnly [:pick \$fullAddr 0 \$slPos]\n\
:local maskPart [:pick \$fullAddr \$slPos [:len \$fullAddr]]\n\
:local cidr (\$netAddr . \$maskPart)\n\
:local dhcpName \"(none)\"\n\
:local dIds [/ip dhcp-server find where interface=\$bName]\n\
:if ([:len \$dIds] > 0) do={ :set dhcpName [/ip dhcp-server get (\$dIds->0) name] }\n\
:local pList \"\"\n\
:foreach bpId in=[/interface bridge port find where bridge=\$bName] do={\n\
:local pIf [/interface bridge port get \$bpId interface]\n\
:if ([:len \$pList] = 0) do={ :set pList \$pIf } else={ :set pList (\$pList . \", \" . \$pIf) }\n\
}\n\
:if ([:len \$pList] = 0) do={ :set pList \"(no ports attached)\" }\n\
:set (\$brNames->\$brCnt) \$bName\n\
:set (\$brIps->\$brCnt) \$gwOnly\n\
:set (\$brCidrs->\$brCnt) \$cidr\n\
:set (\$brDhcps->\$brCnt) \$dhcpName\n\
:set (\$brPorts->\$brCnt) \$pList\n\
:set brCnt (\$brCnt + 1)\n\
}\n\
}\n\
:if (\$brCnt = 0) do={\n\
:put \"\\nError: No configured LAN bridges with IPv4 addresses were found!\"\n\
:error \"Please run wizard_multiwan_fasttrack.rsc first to create your LAN bridges.\"\n\
}\n\
:local hasFlash ([:len [/file find where name=\"flash\"]] > 0)\n\
:local storagePrefix \"\"\n\
:if (\$hasFlash) do={ :set storagePrefix \"flash/\" }\n\
:local guestBridge \"\"\n\
:local guestGw \"\"\n\
:local guestCidr \"\"\n\
:local guestDhcp \"\"\n\
:local portalTitle \"Guest Wi-Fi\"\n\
:local enableIsolation \"yes\"\n\
:local dlMbps 0\n\
:local ulMbps 0\n\
:local rateLimitStr \"\"\n\
:local rateDesc \"Unlimited\"\n\
:local vchDur \"24h\"\n\
:local vchCount 24\n\
:local clearOldVch \"keep\"\n\
:local configConfirmed false\n\
:while (\$configConfirmed = false) do={\n\
:put \"\\n---------- Select LAN Bridge for Guest Hotspot ----------\"\n\
:for idx from=0 to=(\$brCnt - 1) do={\n\
:local bN (\$brNames->\$idx)\n\
:local hsFlag \"\"\n\
:if ([:len [/ip hotspot find where interface=\$bN]] > 0) do={ :set hsFlag \" [Hotspot ALREADY ACTIVE]\" }\n\
:put (\"  [\" . (\$idx + 1) . \"] \" . \$bN . \" | GW: \" . (\$brIps->\$idx) . \" (\" . (\$brCidrs->\$idx) . \") | DHCP: \" . (\$brDhcps->\$idx) . \" | Ports: \" . (\$brPorts->\$idx) . \$hsFlag)\n\
}\n\
:if (\$brCnt = 1) do={\n\
:put \"\\nWARNING: Only 1 LAN bridge exists on this router!\"\n\
:put \"Enabling Hotspot on your ONLY LAN bridge means devices on it will require a voucher for Internet access,\"\n\
:put \"though Winbox/SSH admin access will be preserved when no separate management LAN exists.\"\n\
}\n\
:local selIdx 0\n\
:while (\$selIdx < 1 || \$selIdx > \$brCnt) do={\n\
:put (\"\\nEnter bridge number to use for Guest Hotspot (1-\" . \$brCnt . \"):\")\n\
:local rawIdx [:tonum [/terminal ask]]\n\
:if ([:typeof \$rawIdx] = \"num\") do={ :set selIdx \$rawIdx }\n\
:if (\$selIdx < 1 || \$selIdx > \$brCnt) do={\n\
:put (\"Error: Enter a number from 1 to \" . \$brCnt . \"!\")\n\
}\n\
}\n\
:set guestBridge (\$brNames->(\$selIdx - 1))\n\
:set guestGw (\$brIps->(\$selIdx - 1))\n\
:set guestCidr (\$brCidrs->(\$selIdx - 1))\n\
:set guestDhcp (\$brDhcps->(\$selIdx - 1))\n\
:if (\$guestDhcp = \"(none)\") do={\n\
:put (\"\\nWarning: \" . \$guestBridge . \" has no DHCP server! Make sure guests receive IP addresses in \" . \$guestCidr . \".\")\n\
}\n\
:put \"\\n---------- Captive Portal Page Appearance ----------\"\n\
:local validTitle false\n\
:while (\$validTitle = false) do={\n\
:put \"\\nEnter Portal Title shown on the Wi-Fi login screen (ASCII letters/numbers/spaces, press Enter for 'Guest Wi-Fi'):\"\n\
:local rawTitle [/terminal ask]\n\
:if ([:len \$rawTitle] = 0) do={\n\
:set portalTitle \"Guest Wi-Fi\"\n\
:set validTitle true\n\
} else={\n\
:if ([:len \$rawTitle] <= 40 && (\$rawTitle ~ \"^[A-Za-z0-9 _.,!@#&()+/-]+\\\$\")) do={\n\
:set portalTitle \$rawTitle\n\
:set validTitle true\n\
} else={\n\
:put \"Error: Use up to 40 standard ASCII characters (letters, digits, spaces, - _ . + & #)!\"\n\
}\n\
}\n\
}\n\
:put \"\\n---------- Guest Client Isolation & Bandwidth Limit ----------\"\n\
:set enableIsolation \"\"\n\
:while (\$enableIsolation != \"yes\" && \$enableIsolation != \"no\") do={\n\
:put (\"\\nIsolate Guest clients from each other on \" . \$guestBridge . \" (L2 port horizon + Bridge/IP firewall)\? (yes/no) [Enter='yes']:\")\n\
:local rawIso [/terminal ask]\n\
:if ([:len \$rawIso] = 0) do={ :set rawIso \"yes\" }\n\
:set enableIsolation \$rawIso\n\
:if (\$enableIsolation != \"yes\" && \$enableIsolation != \"no\") do={\n\
:put \"Error: Please answer 'yes' or 'no'!\"\n\
}\n\
}\n\
:local validDl false\n\
:while (\$validDl = false) do={\n\
:put \"\\nEnter per-client DOWNLOAD speed limit in Mbps (1-1000, or 0 for unlimited):\"\n\
:local rawDl [/terminal ask]\n\
:if (\$rawDl ~ \"^[0-9]+\\\$\") do={\n\
:local nDl [:tonum \$rawDl]\n\
:if ([:typeof \$nDl] = \"num\" && \$nDl >= 0 && \$nDl <= 1000) do={\n\
:set dlMbps \$nDl\n\
:set validDl true\n\
}\n\
}\n\
:if (!\$validDl) do={\n\
:put \"Error: Enter an integer from 0 to 1000 (e.g., 20 for 20 Mbps, or 0 for no limit)!\"\n\
}\n\
}\n\
:if (\$dlMbps = 0) do={\n\
:set ulMbps 0\n\
:set rateLimitStr \"\"\n\
:set rateDesc \"Unlimited\"\n\
} else={\n\
:local validUl false\n\
:while (\$validUl = false) do={\n\
:put (\"Enter per-client UPLOAD speed limit in Mbps (1-1000, or press Enter for symmetric \" . \$dlMbps . \" Mbps):\")\n\
:local rawUl [/terminal ask]\n\
:if ([:len \$rawUl] = 0) do={\n\
:set ulMbps \$dlMbps\n\
:set validUl true\n\
} else={\n\
:if (\$rawUl ~ \"^[0-9]+\\\$\") do={\n\
:local nUl [:tonum \$rawUl]\n\
:if ([:typeof \$nUl] = \"num\" && \$nUl >= 1 && \$nUl <= 1000) do={\n\
:set ulMbps \$nUl\n\
:set validUl true\n\
}\n\
}\n\
}\n\
:if (!\$validUl) do={\n\
:put \"Error: Enter an integer from 1 to 1000 (or press Enter)!\"\n\
}\n\
}\n\
:set rateLimitStr (\$ulMbps . \"M/\" . \$dlMbps . \"M\")\n\
:set rateDesc (\$dlMbps . \" Mbps Down / \" . \$ulMbps . \" Mbps Up (MikroTik rx/tx: \" . \$rateLimitStr . \")\")\n\
}\n\
:put \"\\n---------- One-Time 8-Digit Voucher Batch Settings ----------\"\n\
:local existingVchCnt [:len [/ip hotspot user find where comment~\"^VCH[|]\"]]\n\
:set clearOldVch \"keep\"\n\
:if (\$existingVchCnt > 0) do={\n\
:set clearOldVch \"\"\n\
:while (\$clearOldVch != \"keep\" && \$clearOldVch != \"replace\") do={\n\
:put (\"\\nFound \" . \$existingVchCnt . \" existing voucher(s) in Hotspot Users. Keep them or remove unused/expired ones\? (keep/replace) [Enter='keep']:\")\n\
:local rawCo [/terminal ask]\n\
:if ([:len \$rawCo] = 0) do={ :set rawCo \"keep\" }\n\
:set clearOldVch \$rawCo\n\
:if (\$clearOldVch != \"keep\" && \$clearOldVch != \"replace\") do={\n\
:put \"Error: Please answer 'keep' or 'replace'!\"\n\
}\n\
}\n\
}\n\
:local validDur false\n\
:while (\$validDur = false) do={\n\
:put \"\\nEnter voucher validity duration from FIRST login (e.g., 24h, 4h, 7d, 30m, or hours number; press Enter for 24h):\"\n\
:local rawDur [/terminal ask]\n\
:if ([:len \$rawDur] = 0) do={ :set rawDur \"24h\" }\n\
:if (\$rawDur ~ \"^[0-9]+\\\$\") do={ :set rawDur (\$rawDur . \"h\") }\n\
:if (\$rawDur ~ \"^[0-9]+(m|h|d)\\\$\") do={\n\
:local tTest [:totime \$rawDur]\n\
:if ([:typeof \$tTest] = \"time\" && \$tTest >= [:totime \"1m\"] && \$tTest <= [:totime \"365d\"]) do={\n\
:set vchDur \$rawDur\n\
:set validDur true\n\
}\n\
}\n\
:if (!\$validDur) do={\n\
:put \"Error: Enter a valid duration between 1m and 365d (examples: 30m, 4h, 24h, 3d, 7d)!\"\n\
}\n\
}\n\
:local validCnt false\n\
:while (\$validCnt = false) do={\n\
:put \"\\nEnter number of 8-digit vouchers to generate now (1-200, 24 fits 1 A4 page, or 0 to skip) [Enter=24]:\"\n\
:local rawCnt [/terminal ask]\n\
:if ([:len \$rawCnt] = 0) do={ :set rawCnt \"24\" }\n\
:if (\$rawCnt ~ \"^[0-9]+\\\$\") do={\n\
:local nCnt [:tonum \$rawCnt]\n\
:if ([:typeof \$nCnt] = \"num\" && \$nCnt >= 0 && \$nCnt <= 200) do={\n\
:set vchCount \$nCnt\n\
:set validCnt true\n\
}\n\
}\n\
:if (!\$validCnt) do={\n\
:put \"Error: Enter an integer from 0 to 200!\"\n\
}\n\
}\n\
:put \"\\n===============================================================================================\"\n\
:put \"                           GUEST HOTSPOT CONFIGURATION SUMMARY\"\n\
:put \"===============================================================================================\"\n\
:put (\"  [Guest Bridge]       \" . \$guestBridge . \" (Gateway: \" . \$guestGw . \", Subnet: \" . \$guestCidr . \", DHCP: \" . \$guestDhcp . \")\")\n\
:put (\"  [FastTrack Bypass]   Exclude \" . \$guestBridge . \" via !HOTSPOT list (other LANs keep full FastTrack!)\")\n\
:put (\"  [Portal Login Page]  Title: '\" . \$portalTitle . \"' | Single 8-digit code input (\" . \$storagePrefix . \"hotspot...)\")\n\
:put (\"  [Device Policy]      1 code = 1 device (shared-users=1 + MAC address locked on first login)\")\n\
:put (\"  [Client Isolation]   \" . \$enableIsolation . \" (L2 port horizon + Bridge filter + L3 forward block)\")\n\
:put (\"  [Bandwidth Limit]    \" . \$rateDesc)\n\
:put (\"  [Expiry Policy]      Countdown (\" . \$vchDur . \") starts on FIRST login -> disabled (EXPIRED) for 24h -> auto-deleted\")\n\
:if (\$vchCount > 0) do={\n\
:put (\"  [Initial Vouchers]   Generate \" . \$vchCount . \" x 8-digit codes -> \" . \$storagePrefix . \"hotspot_vouchers.html & .txt\")\n\
} else={\n\
:put \"  [Initial Vouchers]   0 (generate anytime later via '/system/script/run hotspot-gen-vouchers')\"\n\
}\n\
:put \"===============================================================================================\"\n\
:local confirmAction \"\"\n\
:while (\$confirmAction != \"yes\" && \$confirmAction != \"retry\" && \$confirmAction != \"no\") do={\n\
:put \"\\nApply Guest Hotspot configuration above\? Type 'yes' to apply, 'retry' to re-enter, or 'no' to cancel:\"\n\
:set confirmAction [/terminal ask]\n\
:if (\$confirmAction != \"yes\" && \$confirmAction != \"retry\" && \$confirmAction != \"no\") do={\n\
:put \"Error: Please type 'yes', 'retry', or 'no'!\"\n\
}\n\
}\n\
:if (\$confirmAction = \"no\") do={\n\
:error \"Cancelled by user. Router configuration was NOT modified.\"\n\
}\n\
:if (\$confirmAction = \"retry\") do={\n\
:put \"\\n\\n\\n===============================================================================================\"\n\
:put \"====================== RESTARTING HOTSPOT ADD-ON WIZARD (NEW ENTRY) ===========================\"\n\
:put \"===============================================================================================\\n\"\n\
}\n\
:if (\$confirmAction = \"yes\") do={\n\
:set configConfirmed true\n\
}\n\
}\n\
:put \"\\n--- Configuration confirmed! Deploying Guest Hotspot Add-on ---\\n\"\n\
:local hsTag \$guestBridge\n\
:if (\$guestBridge ~ \"^bridge-\") do={ :set hsTag [:pick \$guestBridge 7 [:len \$guestBridge]] }\n\
:local hsName (\"hs-\" . \$hsTag)\n\
:local hsProfName (\"hsprof-\" . \$hsTag)\n\
:local uProfName (\"vch-\" . \$hsTag)\n\
:put \"[1/7] Updating HOTSPOT Interface List & FastTrack Exclusion...\"\n\
:if ([:len [/interface list find where name=\"HOTSPOT\"]] = 0) do={\n\
/interface list add name=\"HOTSPOT\" comment=\"Guest Hotspot bridges excluded from FastTrack\"\n\
}\n\
:if ([:len [/interface list member find where list=\"HOTSPOT\" and interface=\$guestBridge]] = 0) do={\n\
/interface list member add list=\"HOTSPOT\" interface=\$guestBridge\n\
}\n\
:foreach ftId in=[/ip firewall filter find where action=\"fasttrack-connection\" and !dynamic] do={\n\
/ip firewall filter set \$ftId in-interface-list=!HOTSPOT out-interface-list=!HOTSPOT\n\
}\n\
:local slPos [:find \$guestCidr \"/\"]\n\
:local netStr [:pick \$guestCidr 0 \$slPos]\n\
:local maskNum [:tonum [:pick \$guestCidr (\$slPos + 1) [:len \$guestCidr]]]\n\
:local d1 [:find \$netStr \".\"]\n\
:local d2 [:find \$netStr \".\" (\$d1 + 1)]\n\
:local d3 [:find \$netStr \".\" (\$d2 + 1)]\n\
:local oct1 [:pick \$netStr 0 \$d1]\n\
:local oct2 [:pick \$netStr (\$d1 + 1) \$d2]\n\
:local oct3 [:tonum [:pick \$netStr (\$d2 + 1) \$d3]]\n\
:local oCnt 1\n\
:if (\$maskNum = 23) do={ :set oCnt 2 }\n\
:if (\$maskNum = 22) do={ :set oCnt 4 }\n\
:local oct3List [:tostr \$oct3]\n\
:if (\$oCnt > 1) do={\n\
:for k from=1 to=(\$oCnt - 1) do={ :set oct3List (\$oct3List . \"|\" . (\$oct3 + \$k)) }\n\
}\n\
:local guestRx (\"^\" . \$oct1 . \"[.]\" . \$oct2 . \"[.](\" . \$oct3List . \")[.]\")\n\
:do { /ip firewall connection remove [find where (src-address~\$guestRx or dst-address~\$guestRx)] } on-error={}\n\
:put \"[2/7] Hardening Router Management Access from Guest Network...\"\n\
/ip dns set allow-remote-requests=yes\n\
:do { /ip firewall filter remove [find where comment=\"HOTSPOT_ADDON_BLOCK_MGMT\"] } on-error={}\n\
:local nonHotspotLans 0\n\
:foreach bId in=[/interface bridge find where !dynamic] do={\n\
:local bN [/interface bridge get \$bId name]\n\
:if ([:len [/ip address find where interface=\$bN and !dynamic]] > 0) do={\n\
:if ([:len [/interface list member find where list=\"HOTSPOT\" and interface=\$bN]] = 0) do={\n\
:set nonHotspotLans (\$nonHotspotLans + 1)\n\
}\n\
}\n\
}\n\
:if (\$nonHotspotLans > 0) do={\n\
:local dropWanIds [/ip firewall filter find where chain=\"input\" and !dynamic and in-interface-list=\"WAN\" and action=\"drop\"]\n\
:if ([:len \$dropWanIds] > 0) do={\n\
/ip firewall filter add chain=input in-interface-list=HOTSPOT protocol=tcp dst-port=21,22,23,8080,8291,8728,8729             action=drop comment=\"HOTSPOT_ADDON_BLOCK_MGMT\" place-before=(\$dropWanIds->0)\n\
} else={\n\
/ip firewall filter add chain=input in-interface-list=HOTSPOT protocol=tcp dst-port=21,22,23,8080,8291,8728,8729             action=drop comment=\"HOTSPOT_ADDON_BLOCK_MGMT\"\n\
}\n\
:if ([:len [/interface list find where name=\"LAN_TRUSTED\"]] = 0) do={\n\
/interface list add name=\"LAN_TRUSTED\" comment=\"Trusted non-Hotspot LANs for Winbox/MAC-Winbox\"\n\
}\n\
:do { /interface list member remove [find where list=\"LAN_TRUSTED\"] } on-error={}\n\
:foreach bId in=[/interface bridge find where !dynamic] do={\n\
:local bN [/interface bridge get \$bId name]\n\
:if ([:len [/interface list member find where list=\"HOTSPOT\" and interface=\$bN]] = 0) do={\n\
:do { /interface list member add list=\"LAN_TRUSTED\" interface=\$bN } on-error={}\n\
}\n\
}\n\
:do { /tool mac-server set allowed-interface-list=LAN_TRUSTED } on-error={}\n\
:do { /tool mac-server mac-winbox set allowed-interface-list=LAN_TRUSTED } on-error={}\n\
:do { /ip neighbor discovery-settings set discover-interface-list=LAN_TRUSTED } on-error={}\n\
:put \"   -> Blocked Winbox/SSH/API & MAC-Winbox from Guest Hotspot (admin access stays active on trusted LANs).\"\n\
} else={\n\
:put \"   -> Only 1 LAN bridge exists on router: keeping Winbox/SSH reachable so you are not locked out.\"\n\
}\n\
:put \"[3/7] Configuring Client-to-Client Isolation & Guest DHCP Lease...\"\n\
:do { /interface bridge filter remove [find where comment=(\"HOTSPOT_ISOLATE_\" . \$guestBridge)] } on-error={}\n\
:do { /ip firewall filter remove [find where comment=(\"HOTSPOT_L3_ISOLATE_\" . \$guestBridge)] } on-error={}\n\
:if (\$enableIsolation = \"yes\") do={\n\
:foreach bpId in=[/interface bridge port find where bridge=\$guestBridge] do={\n\
:do { /interface bridge port set \$bpId horizon=1 } on-error={}\n\
}\n\
:do { /interface bridge filter add chain=forward in-bridge=\$guestBridge out-bridge=\$guestBridge action=drop comment=(\"HOTSPOT_ISOLATE_\" . \$guestBridge) } on-error={}\n\
:local fwdDropIds [/ip firewall filter find where chain=\"forward\" and !dynamic and in-interface-list=\"WAN\"]\n\
:if ([:len \$fwdDropIds] > 0) do={\n\
/ip firewall filter add chain=forward in-interface=\$guestBridge out-interface=\$guestBridge action=drop             comment=(\"HOTSPOT_L3_ISOLATE_\" . \$guestBridge) place-before=(\$fwdDropIds->0)\n\
} else={\n\
/ip firewall filter add chain=forward in-interface=\$guestBridge out-interface=\$guestBridge action=drop             comment=(\"HOTSPOT_L3_ISOLATE_\" . \$guestBridge)\n\
}\n\
:put (\"   -> Enabled L2 (horizon=1 + bridge filter) & L3 client isolation on \" . \$guestBridge . \".\")\n\
} else={\n\
:foreach bpId in=[/interface bridge port find where bridge=\$guestBridge] do={\n\
:do { /interface bridge port set \$bpId horizon=none } on-error={}\n\
}\n\
:put \"   -> Client-to-client isolation skipped.\"\n\
}\n\
:do { /ip dhcp-server set [find where interface=\$guestBridge] lease-time=1h authoritative=yes } on-error={}\n\
:put \"[4/7] Deploying Hotspot Server & Single-Field 8-Digit Captive Portal Page...\"\n\
:do { /ip hotspot active remove [find where server=\$hsName] } on-error={}\n\
:do { /ip hotspot remove [find where (name=\$hsName or interface=\$guestBridge)] } on-error={}\n\
:do { /ip hotspot profile remove [find where name=\$hsProfName] } on-error={}\n\
:local targetHtmlDir (\$storagePrefix . \"hotspot-\" . \$hsTag)\n\
:do {\n\
/ip hotspot profile add name=\$hsProfName hotspot-address=\$guestGw dns-name=\"\" html-directory=\$targetHtmlDir         login-by=cookie,http-pap,mac-cookie http-cookie-lifetime=30d\n\
} on-error={\n\
:do {\n\
/ip hotspot profile add name=\$hsProfName hotspot-address=\$guestGw dns-name=\"\" html-directory=\$targetHtmlDir             login-by=cookie,http-pap http-cookie-lifetime=30d\n\
} on-error={\n\
:set targetHtmlDir (\$storagePrefix . \"hotspot\")\n\
/ip hotspot profile add name=\$hsProfName hotspot-address=\$guestGw dns-name=\"\" html-directory=\$targetHtmlDir             login-by=cookie,http-pap http-cookie-lifetime=30d\n\
}\n\
}\n\
/ip hotspot add name=\$hsName interface=\$guestBridge profile=\$hsProfName address-pool=none addresses-per-mac=1     idle-timeout=15m keepalive-timeout=2m disabled=no\n\
:delay 1s\n\
:if ([:len [/file find where name=(\$targetHtmlDir . \"/login.html\")]] = 0) do={\n\
:do { /ip hotspot reset-html [find where name=\$hsName] } on-error={}\n\
:delay 1s\n\
}\n\
:if ([:len [/file find where name=(\$targetHtmlDir . \"/login.html\")]] = 0) do={\n\
:set targetHtmlDir [/ip hotspot profile get [find where name=\$hsProfName] html-directory]\n\
:if (\$hasFlash && !(\$targetHtmlDir ~ \"^flash/\")) do={\n\
:set targetHtmlDir (\"flash/\" . \$targetHtmlDir)\n\
:do { /ip hotspot profile set [find where name=\$hsProfName] html-directory=\$targetHtmlDir } on-error={}\n\
}\n\
:do { /ip hotspot reset-html [find where name=\$hsName] } on-error={}\n\
:delay 1s\n\
}\n\
:local loginHtml (\"<!DOCTYPE html>\\r\\n<html lang=\\\"uk\\\">\\r\\n<head>\\r\\n<meta charset=\\\"utf-8\\\">\\r\\n<meta name=\\\"viewport\\\" content=\\\"width=device-width,initial-scale=1,maximum-scale=1\\\">\\r\\n<meta http-equiv=\\\"pragma\\\" content=\\\"no-cache\\\">\\r\\n<meta http-equiv=\\\"expires\\\" content=\\\"-1\\\">\\r\\n<title>\" . \$portalTitle . \"</title>\\r\\n<style>\\r\\n*{box-sizing:border-box;margin:0;padding:0}\\r\\nbody{font-family:-apple-system,BlinkMacSystemFont,\\\"Segoe UI\\\",Roboto,Arial,sans-serif;background:#0f172a;color:#f8fafc;min-height:100vh;display:flex;align-items:center;justify-content:center;padding:16px}\\r\\n.card{background:#1e293b;border:1px solid #334155;border-radius:16px;width:100%;max-width:380px;padding:28px 22px;box-shadow:0 12px 30px rgba(0,0,0,.45);text-align:center}\\r\\n.icon{width:56px;height:56px;margin:0 auto 14px;background:#2563eb;border-radius:14px;display:flex;align-items:center;justify-content:center;font-size:18px;font-weight:700;letter-spacing:.5px}\\r\\nh1{font-size:20px;font-weight:700;margin-bottom:6px;color:#fff}\\r\\n.sub{font-size:13px;color:#94a3b8;margin-bottom:20px;line-height:1.45}\\r\\n.err{background:#450a0a;border:1px solid #dc2626;color:#fecaca;font-size:13px;padding:10px 12px;border-radius:10px;margin-bottom:16px;line-height:1.4}\\r\\n.inp{width:100%;padding:14px 12px;font-size:22px;font-weight:700;letter-spacing:4px;text-align:center;border-radius:10px;border:1px solid #475569;background:#0f172a;color:#fff;outline:none;margin-bottom:14px}\\r\\n.inp:focus{border-color:#3b82f6;box-shadow:0 0 0 3px rgba(59,130,246,.25)}\\r\\n.inp::placeholder{font-size:15px;letter-spacing:1px;font-weight:400;color:#64748b}\\r\\n.btn{width:100%;padding:14px;font-size:16px;font-weight:600;border:none;border-radius:10px;background:#2563eb;color:#fff;cursor:pointer}\\r\\n.btn:active{background:#1d4ed8}\\r\\n.foot{margin-top:16px;font-size:11px;color:#64748b}\\r\\n</style>\\r\\n\\\$(if chap-id)<script src=\\\"/md5.js\\\"></script>\\\$(endif)\\r\\n<script>\\r\\nfunction doVoucherLogin(){\\r\\n var c=document.getElementById('vcode').value.replace(/[^0-9]/g,'');\\r\\n if(c.length!==8){alert('Введіть 8-значний цифровий код / Enter 8-digit numeric code');return false;}\\r\\n document.login.username.value=c;\\r\\n \\\$(if chap-id)\\r\\n document.login.password.value=(typeof hexMD5==='function')\\\?hexMD5('\\\$(chap-id)'+c+'\\\$(chap-challenge)'):c;\\r\\n \\\$(else)\\r\\n document.login.password.value=c;\\r\\n \\\$(endif)\\r\\n return true;\\r\\n}\\r\\n</script>\\r\\n</head>\\r\\n<body>\\r\\n<div class=\\\"card\\\">\\r\\n <div class=\\\"icon\\\">Wi-Fi</div>\\r\\n <h1>\" . \$portalTitle . \"</h1>\\r\\n <p class=\\\"sub\\\">Введіть одноразовий 8-значний код доступу<br>Enter your 8-digit access voucher code</p>\\r\\n \\\$(if error)<div class=\\\"err\\\">Код недійсний, закріплений за іншим пристроєм або термін його дії минув.<br><small>(\\\$(error))</small></div>\\\$(endif)\\r\\n <form name=\\\"login\\\" action=\\\"\\\$(link-login-only)\\\" method=\\\"post\\\" onsubmit=\\\"return doVoucherLogin()\\\">\\r\\n  <input type=\\\"hidden\\\" name=\\\"dst\\\" value=\\\"\\\$(link-orig)\\\">\\r\\n  <input type=\\\"hidden\\\" name=\\\"popup\\\" value=\\\"true\\\">\\r\\n  <input type=\\\"hidden\\\" name=\\\"username\\\" value=\\\"\\\">\\r\\n  <input type=\\\"hidden\\\" name=\\\"password\\\" value=\\\"\\\">\\r\\n  <input id=\\\"vcode\\\" class=\\\"inp\\\" type=\\\"tel\\\" inputmode=\\\"numeric\\\" pattern=\\\"[0-9 ]*\\\" maxlength=\\\"11\\\" placeholder=\\\"12345678\\\" autocomplete=\\\"one-time-code\\\" autofocus required>\\r\\n  <button class=\\\"btn\\\" type=\\\"submit\\\">Підключитися / Connect</button>\\r\\n </form>\\r\\n <div class=\\\"foot\\\">1 код = 1 пристрій &bull; One voucher per device</div>\\r\\n</div>\\r\\n</body>\\r\\n</html>\")\n\
:local loginPath (\$targetHtmlDir . \"/login.html\")\n\
:local wroteHtml false\n\
:if ([:len [/file find where name=\$loginPath]] > 0) do={\n\
:do {\n\
/file set [find where name=\$loginPath] contents=\$loginHtml\n\
:set wroteHtml true\n\
} on-error={}\n\
}\n\
:if (!\$wroteHtml) do={\n\
:do { /file remove [find where name=\$loginPath] } on-error={}\n\
:do {\n\
/file add name=\$loginPath contents=\$loginHtml\n\
:set wroteHtml true\n\
} on-error={}\n\
}\n\
:put (\"   -> Custom 8-digit voucher login page written to: \" . \$loginPath)\n\
:put \"[5/7] Creating Voucher User Profile (1 Code = 1 MAC, Speed Limit & First-Login Timer)...\"\n\
:local onLoginSrc \":local uName \\\$user\\r\\n:local cMac \\\$\\\"mac-address\\\"\\r\\n:local uList [/ip hotspot user find where name=\\\$uName]\\r\\n:if ([:len \\\$uList] > 0) do={\\r\\n :local uId (\\\$uList->0)\\r\\n :local curMac [:tostr [/ip hotspot user get \\\$uId mac-address]]\\r\\n :if (([:len \\\$curMac] = 0 || \\\$curMac = \\\"00:00:00:00:00:00\\\") && [:len \\\$cMac] > 0) do={\\r\\n  :do { /ip hotspot user set \\\$uId mac-address=\\\$cMac } on-error={}\\r\\n }\\r\\n :local cmt [:tostr [/ip hotspot user get \\\$uId comment]]\\r\\n :if ([:pick \\\$cmt 0 4] = \\\"VCH|\\\") do={\\r\\n  :local rest [:pick \\\$cmt 4 [:len \\\$cmt]]\\r\\n  :local p1 [:find \\\$rest \\\"|\\\"]\\r\\n  :if ([:typeof \\\$p1] = \\\"num\\\") do={\\r\\n   :local st [:pick \\\$rest 0 \\\$p1]\\r\\n   :local rest2 [:pick \\\$rest (\\\$p1 + 1) [:len \\\$rest]]\\r\\n   :local p2 [:find \\\$rest2 \\\"|\\\"]\\r\\n   :local tVal \\\$rest2\\r\\n   :if ([:typeof \\\$p2] = \\\"num\\\") do={ :set tVal [:pick \\\$rest2 0 \\\$p2] }\\r\\n   :local nowStr [:tostr [:timestamp]]\\r\\n   :local dotP [:find \\\$nowStr \\\".\\\"]\\r\\n   :if ([:typeof \\\$dotP] = \\\"num\\\") do={ :set nowStr [:pick \\\$nowStr 0 \\\$dotP] }\\r\\n   :local now [:totime \\\$nowStr]\\r\\n   :local minNtp [:totime \\\"2600w\\\"]\\r\\n   :local dStr ([:tostr [/system clock get date]] . \\\" \\\" . [:pick [:tostr [/system clock get time]] 0 5])\\r\\n   :if (\\\$st = \\\"NEW\\\") do={\\r\\n    :local dur [:totime \\\$tVal]\\r\\n    :if ([:typeof \\\$dur] = \\\"time\\\") do={\\r\\n     :if (\\\$now >= \\\$minNtp) do={\\r\\n      :local exp (\\\$now + \\\$dur)\\r\\n      :do { /ip hotspot user set \\\$uId comment=(\\\"VCH|ACT|\\\" . [:tostr \\\$exp] . \\\"|dur=\\\" . \\\$tVal . \\\",login=\\\" . \\\$dStr) } on-error={}\\r\\n      :log info (\\\"Hotspot voucher \\\" . \\\$uName . \\\" activated by MAC \\\" . \\\$cMac . \\\" (valid \\\" . \\\$tVal . \\\")\\\")\\r\\n     } else={\\r\\n      :do { /ip hotspot user set \\\$uId comment=(\\\"VCH|WAIT|\\\" . \\\$tVal . \\\"|awaiting-ntp\\\") } on-error={}\\r\\n      :log info (\\\"Hotspot voucher \\\" . \\\$uName . \\\" activated by MAC \\\" . \\\$cMac . \\\" (awaiting NTP, valid \\\" . \\\$tVal . \\\")\\\")\\r\\n     }\\r\\n    }\\r\\n   }\\r\\n   :if (\\\$st = \\\"ACT\\\" && \\\$now >= \\\$minNtp) do={\\r\\n    :local exp [:totime \\\$tVal]\\r\\n    :if ([:typeof \\\$exp] = \\\"time\\\" && \\\$now >= \\\$exp) do={\\r\\n     :local delAt (\\\$now + [:totime \\\"1d\\\"])\\r\\n     :do { /ip hotspot user set \\\$uId disabled=yes comment=(\\\"VCH|EXPIRED|\\\" . [:tostr \\\$delAt] . \\\"|expired=\\\" . \\\$dStr) } on-error={}\\r\\n     :do { /ip hotspot cookie remove [find where user=\\\$uName] } on-error={}\\r\\n     :do { /ip hotspot active remove [find where user=\\\$uName] } on-error={}\\r\\n     :log info (\\\"Hotspot voucher \\\" . \\\$uName . \\\" expired -> disabled for 24h\\\")\\r\\n    }\\r\\n   }\\r\\n  }\\r\\n }\\r\\n}\"\n\
:if ([:len [/ip hotspot user profile find where name=\$uProfName]] > 0) do={\n\
/ip hotspot user profile set [find where name=\$uProfName] shared-users=1 add-mac-cookie=yes mac-cookie-timeout=30d         status-autorefresh=1m transparent-proxy=no on-login=\$onLoginSrc\n\
} else={\n\
/ip hotspot user profile add name=\$uProfName shared-users=1 add-mac-cookie=yes mac-cookie-timeout=30d         status-autorefresh=1m transparent-proxy=no on-login=\$onLoginSrc\n\
}\n\
:if ([:len \$rateLimitStr] > 0) do={\n\
/ip hotspot user profile set [find where name=\$uProfName] rate-limit=\$rateLimitStr\n\
} else={\n\
:do { /ip hotspot user profile unset [find where name=\$uProfName] rate-limit } on-error={}\n\
}\n\
:put \"[6/7] Enabling Voucher Expiration & 24h Retention Cleanup Scheduler...\"\n\
:do { /system scheduler remove [find where name=\"hotspot_voucher_gc\"] } on-error={}\n\
/system scheduler add name=\"hotspot_voucher_gc\" interval=1m start-time=startup policy=read,write,policy,test     comment=\"Disables expired Hotspot vouchers (EXPIRED for 24h) and auto-deletes after 24h\"     on-event=\"/system script run hotspot_voucher_cleanup\"\n\
:put \"[7/7] Generating Initial 8-Digit Voucher Batch (HTML Cards & TXT)...\"\n\
:if (\$clearOldVch = \"replace\") do={\n\
:do { /ip hotspot user remove [find where comment~\"^VCH[|](NEW|EXPIRED)[|]\"] } on-error={}\n\
:put \"   -> Cleared previous unused/expired vouchers.\"\n\
}\n\
:local txtPath (\$storagePrefix . \"hotspot_vouchers.txt\")\n\
:local txtPathNoExt (\$storagePrefix . \"hotspot_vouchers\")\n\
:local htmlPath (\$storagePrefix . \"hotspot_vouchers.html\")\n\
:if (\$vchCount > 0) do={\n\
:local dateNow [:tostr [/system clock get date]]\n\
:local timeNow [:pick [:tostr [/system clock get time]] 0 8]\n\
:local durTime [:totime \$vchDur]\n\
:local txtOut (\"============================================================\\r\\n\" . \" MIKROTIK GUEST HOTSPOT - ONE-TIME VOUCHERS (1 CODE = 1 DEV)\\r\\n\" . \" Portal: \" . \$portalTitle . \" (\" . \$guestBridge . \") | Validity: \" . \$vchDur . \" from first login\\r\\n\" . \" Speed:  \" . \$rateDesc . \"\\r\\n\" . \" Batch:  \" . \$dateNow . \" \" . \$timeNow . \" | Count: \" . \$vchCount . \" codes\\r\\n\" . \"============================================================\\r\\n\\r\\n\")\n\
:local htmlCells \"\"\n\
:local rowLine \"\"\n\
:local colCnt 0\n\
:local genDone 0\n\
:while (\$genDone < \$vchCount) do={\n\
:local code [:tostr [:rndnum from=10000000 to=99999999]]\n\
:if ([:len [/ip hotspot user find where name=\$code]] = 0) do={\n\
/ip hotspot user add server=\$hsName name=\$code password=\$code profile=\$uProfName limit-uptime=\$durTime comment=(\"VCH|NEW|\" . \$vchDur . \"|batch=\" . \$dateNow)\n\
:local cFmt ([:pick \$code 0 4] . \" \" . [:pick \$code 4 8])\n\
:set htmlCells (\$htmlCells . \"<p>\" . \$cFmt . \"</p>\")\n\
:set rowLine (\$rowLine . \"  \" . \$code)\n\
:set colCnt (\$colCnt + 1)\n\
:set genDone (\$genDone + 1)\n\
:if (\$colCnt = 5 || \$genDone = \$vchCount) do={\n\
:set txtOut (\$txtOut . \$rowLine . \"\\r\\n\")\n\
:set rowLine \"\"\n\
:set colCnt 0\n\
}\n\
}\n\
}\n\
:local htmlOut (\"<!DOCTYPE html><html lang='uk'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>\" . \$portalTitle . \" - Vouchers</title><style>*{box-sizing:border-box;margin:0;padding:0}body{font:13px/1.35 system-ui,-apple-system,'Segoe UI',Roboto,Arial,sans-serif;background:#f1f5f9;color:#0f172a;padding:18px}.h,.g{max-width:920px;margin:0 auto}.h{background:#fff;border:1px solid #cbd5e1;border-radius:10px;padding:14px 18px;margin-bottom:16px;display:flex;justify-content:space-between;align-items:center;gap:12px}h1{font-size:18px;margin-bottom:3px}.h span{color:#475569;font-size:12.5px}button{background:#2563eb;color:#fff;border:0;border-radius:8px;padding:10px 18px;font:600 14px system-ui,sans-serif;cursor:pointer;white-space:nowrap}button:hover{background:#1d4ed8}.g{display:grid;grid-template-columns:repeat(3,1fr);gap:12px;counter-reset:v}p{background:#fff;border:1.5px dashed #64748b;border-radius:10px;padding:14px 10px;text-align:center;font:700 27px/1.3 Consolas,'Cascadia Mono','SF Mono','Liberation Mono','DejaVu Sans Mono','Courier New',monospace;font-variant-numeric:tabular-nums;letter-spacing:2.5px;color:#0f172a;break-inside:avoid;page-break-inside:avoid}p::before,p::after{display:block;font:600 11.5px/1.25 system-ui,-apple-system,'Segoe UI',Arial,sans-serif;letter-spacing:0;color:#475569}p::before{counter-increment:v;content:'#' counter(v) '  |  \" . \$portalTitle . \"';margin-bottom:6px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}p::after{content:'Термін дії: \" . \$vchDur . \"  |  1 пристрій';font-weight:400;color:#64748b;margin-top:6px}@media(max-width:680px){.g{grid-template-columns:repeat(2,1fr)}p{font-size:23px}}@media(max-width:440px){.g{grid-template-columns:1fr}.h{flex-direction:column;align-items:stretch}}@media print{@page{size:A4;margin:10mm}body{background:#fff;padding:0}button{display:none}.h{border:0;border-bottom:1.5px solid #94a3b8;border-radius:0;padding:0 0 8px;margin-bottom:10px}.g{gap:8px;grid-template-columns:repeat(3,1fr)}p{border-color:#334155;font-size:22pt;padding:11px 8px}}</style></head><body><div class='h'><div><h1>\" . \$portalTitle . \" — Коди доступу (\" . \$vchCount . \" шт.)</h1><span>Мережа: \" . \$guestBridge . \" &bull; Дійсний: \" . \$vchDur . \" з 1-го входу &bull; Швидкість: \" . \$rateDesc . \" &bull; Партія: \" . \$dateNow . \" \" . \$timeNow . \"</span></div><button onclick='window.print()'>Роздрукувати / Print</button></div><div class='g'>\" . \$htmlCells . \"</div></body></html>\")\n\
:do { /file remove [find where name=\$txtPath] } on-error={}\n\
:do { /file remove [find where name=\$htmlPath] } on-error={}\n\
:local wroteTxt false\n\
:local wroteHtml false\n\
:do { /file add name=\$txtPath contents=\$txtOut; :set wroteTxt true } on-error={}\n\
:if (!\$wroteTxt) do={\n\
:do {\n\
/file print file=\$txtPathNoExt where name=\"\"\n\
:delay 1500ms\n\
/file set [find where name=\$txtPath] contents=\$txtOut\n\
:set wroteTxt true\n\
} on-error={}\n\
}\n\
:do { /file add name=\$htmlPath contents=\$htmlOut; :set wroteHtml true } on-error={}\n\
:put (\"   -> Generated \" . \$vchCount . \" vouchers -> saved \" . \$htmlPath . \" & \" . \$txtPath)\n\
} else={\n\
:put \"   -> Initial batch skipped (0 vouchers requested).\"\n\
}\n\
:put \"\\n===============================================================================================\"\n\
:put \"                     GUEST HOTSPOT & VOUCHER SYSTEM DEPLOYED SUCCESSFULLY!\"\n\
:put \"===============================================================================================\"\n\
:put (\"  - Guest Hotspot Active on : \" . \$guestBridge . \" (Portal IP: http://\" . \$guestGw . \"/login)\")\n\
:if (\$vchCount > 0) do={\n\
:put (\"  - Printable HTML Cards    : Winbox -> Files -> \" . \$htmlPath)\n\
:put (\"  - Plain-Text Voucher List : Winbox -> Files -> \" . \$txtPath)\n\
}\n\
:put \"  - Generate New Batches    : /system/script/run hotspot-gen-vouchers\"\n\
:put \"  - Monitor Voucher States  : Winbox -> IP -> Hotspot -> Users (NEW -> ACT -> EXPIRED 24h -> deleted)\"\n\
:put \"  - Remove Hotspot Anytime  : /system/script/run hotspot-remove\"\n\
:if (\$enableIsolation = \"yes\") do={\n\
:put \"  - Wi-Fi AP Tip            : Also enable 'Client Isolation / Guest Mode' on external Wi-Fi APs.\"\n\
}\n\
:put \"\\n*** GLORY TO UKRAINE! ***\"\n\
:put \"===============================================================================================\""
