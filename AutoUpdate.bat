@echo off
setlocal enabledelayedexpansion
:: 必须保留 UTF-8 设置
chcp 65001 >nul
cd /d "E:\SoftWare\cloudflareIp\CloudflareST146"

echo =================================================
echo [Step 1] Init
echo -------------------------------------------------
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings" /v ProxyEnable /t REG_DWORD /d 0 /f >nul
if exist "ip_new.txt" del "ip_new.txt"

echo [Step 2] SpeedTest (Running...)
:: --- 这里的 :: 去掉了，现在会正常测速 ---
if exist "cfst.exe" (
    echo Starting SpeedTest...
    cfst.exe -f ip_source.txt -n 500 -dn 10 -dt 4 -tl 300 -o result.csv -p 0
)

if not exist "result.csv" (
    echo [Error] result.csv not found!
    pause
    exit
)
echo [Status] Reading result.csv ...

echo =================================================
echo [Step 3] Filtering (Fixed: No Data Loss)
echo -------------------------------------------------
set "PSFile=final_process.ps1"
if exist "%PSFile%" del "%PSFile%"

:: --- 写入脚本 ---
echo Write-Host "--- Analyzing ---" -ForegroundColor Cyan > "%PSFile%"
echo $finalList = @() >> "%PSFile%"
echo $csv = Import-Csv "result.csv" -Header A,B,C,D,E,Speed,Region -Encoding Default ^| Select-Object -Skip 1 >> "%PSFile%"
echo Write-Host "Rows: $($csv.Count)" >> "%PSFile%"

echo $candidates = @() >> "%PSFile%"
echo foreach ($row in $csv) { >> "%PSFile%"
echo     $s = 0; try { $s = [double]$row.Speed } catch {} >> "%PSFile%"
echo     if ($s -gt 0) { >> "%PSFile%"
echo         $obj = New-Object PSObject -Property @{ IP=$row.A; Speed=$s; Region=$row.Region } >> "%PSFile%"
echo         $candidates += $obj >> "%PSFile%"
echo     } >> "%PSFile%"
echo } >> "%PSFile%"
echo Write-Host "Valid Nodes: $($candidates.Count)" -ForegroundColor Yellow >> "%PSFile%"

:: 1. Top 5 Global
echo $top5 = $candidates ^| Sort-Object Speed -Descending ^| Select-Object -First 5 >> "%PSFile%"
echo if ($top5) { $finalList += $top5; Write-Host "Top5: Added" } >> "%PSFile%"

:: 2. Best USA
echo $us = $candidates ^| Where-Object { $_.Region -match 'US^|SJC^|LAX^|SEA^|JFK' } ^| Sort-Object Speed -Descending ^| Select-Object -First 1 >> "%PSFile%"
echo if ($us) { >> "%PSFile%"
echo     $finalList += $us >> "%PSFile%"
echo     Write-Host "USA: Found ($($us.Region))" -ForegroundColor Green >> "%PSFile%"
echo } else { Write-Host "USA: Not Found" -ForegroundColor Red } >> "%PSFile%"

:: 3. Best Japan
echo $jp = $candidates ^| Where-Object { $_.Region -match 'JP^|NRT^|KIX^|HND' } ^| Sort-Object Speed -Descending ^| Select-Object -First 1 >> "%PSFile%"
echo if ($jp) { >> "%PSFile%"
echo     $finalList += $jp >> "%PSFile%"
echo     Write-Host "Japan: Found ($($jp.Region))" -ForegroundColor Green >> "%PSFile%"
echo } >> "%PSFile%"

:: 4. Output (Fixed Sort-Object)
echo if ($finalList.Count -gt 0) { >> "%PSFile%"
echo     # --- 关键修改：用 Sort-Object 去重，保留所有数据 --- >> "%PSFile%"
echo     $unique = $finalList ^| Sort-Object -Property IP -Unique >> "%PSFile%"
echo     foreach ($node in $unique) { >> "%PSFile%"
echo         $r = $node.Region >> "%PSFile%"
echo         $n = $r >> "%PSFile%"
echo         # Mapping to Safe English Names >> "%PSFile%"
echo         if ($r -match 'HKG') { $n='HK' } >> "%PSFile%"
echo         elseif ($r -match 'JP^|NRT^|KIX') { $n='JP' } >> "%PSFile%"
echo         elseif ($r -match 'US^|SJC^|LAX^|SEA') { $n='USA' } >> "%PSFile%"
echo         elseif ($r -match 'SG^|SIN') { $n='SGP' } >> "%PSFile%"
echo         elseif ($r -match 'TW^|TPE') { $n='TW' } >> "%PSFile%"
echo         elseif ($r -match 'KR^|ICN') { $n='KR' } >> "%PSFile%"
echo         elseif ($r -match 'LHR^|GB') { $n='UK' } >> "%PSFile%"
echo         $line = $node.IP + ":443#" + $n + "_" + $node.Speed + "M" >> "%PSFile%"
echo         Add-Content "ip_new.txt" $line >> "%PSFile%"
echo     } >> "%PSFile%"
echo     Write-Host "Success!" -ForegroundColor Cyan >> "%PSFile%"
echo } else { Write-Host "Result Empty" -ForegroundColor Red } >> "%PSFile%"

:: 执行脚本
powershell -NoProfile -ExecutionPolicy Bypass -File "%PSFile%"
del "%PSFile%"

echo.
echo =================================================
echo [Step 4] Validation
echo -------------------------------------------------
if not exist "ip_new.txt" (
    echo [Failed] ip_new.txt was not generated.
    pause
    exit
)

echo [Preview Content]
type ip_new.txt
echo.
echo [Success] Updating ip.txt ...
move /y ip_new.txt ip.txt

echo =================================================
echo [Step 5] Git Upload
echo -------------------------------------------------
git config --global http.proxy http://127.0.0.1:7890
git config --global https.proxy http://127.0.0.1:7890
git config --global http.sslVerify false

git pull origin main --rebase
git add ip.txt
git commit -m "Auto update (Final Fix)"
git push origin master:main

echo.
echo [Done] Restoring Proxy...
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings" /v ProxyEnable /t REG_DWORD /d 1 /f >nul

echo =================================================
echo 全部完成！30秒后自动关闭。
timeout /t 30	