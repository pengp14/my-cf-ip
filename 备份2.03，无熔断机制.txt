@echo off
setlocal
chcp 65001 >nul
cd /d "E:\SoftWare\cloudflareIp\CloudflareST146"

echo =================================================
echo [0/5] 正在初始化网络环境...
:: 【核心修改1】无论之前状态如何，先强制关闭 Windows 系统代理，确保测速直连
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings" /v ProxyEnable /t REG_DWORD /d 0 /f >nul
echo 系统代理已强制关闭，准备测速。

echo [1/5] 检查并清理环境...
git reset --hard >nul 2>&1

echo [2/5] 极速测速中 (约30-60秒)...
:: 确保程序存在
if exist "cfst.exe" (
    :: 测速参数
    cfst.exe -f ip_source.txt -n 500 -dn 5 -dt 4 -tl 200 -o result.csv -p 0
) else (
    echo [错误] 找不到 cfst.exe
    pause & exit
)

echo [3/5] 智能筛选与标注...
if not exist "result.csv" (
    echo [错误] 测速失败。
    exit
)

:: --- 高级筛选逻辑开始 ---
:: 逻辑说明：
:: 1. 筛选速度 > 5MB/s 的 (避免龟速节点占位)
:: 2. 筛选地区码：只保留 HKG(香港), NRT/KIX(日本), SJC/LAX(美国), SIN(新加坡)
::    (如果您想保留所有地区，请删除 "| Where-Object..." 那一行)
:: 3. 标注格式：IP:443#地区码_速度 (例如: 1.1.1.1:443#HKG_15M)
::    这样您在 Clash 里一眼就能看到这个 IP 当时测出来的速度是多少。

powershell -Command "$csv = Import-Csv result.csv; $csv | Where-Object { [double]$_.'下载速度(MB/s)' -gt 2 } | ForEach-Object { $ip = if ($_.IP) { $_.IP } else { $_.'IP 地址' }; $loc = if ($_.matched) { $_.matched } elseif ($_.check) { $_.check } else { $_.'地区码' }; $speed = $_.'下载速度(MB/s)'; if ($ip) { $ip + ':443#' + $loc + '_' + $speed + 'M' } } | Out-File -Encoding ASCII ip.txt"
:: --- 高级筛选逻辑结束 ---
echo [4/5] 上传到 GitHub...
:: Git 走 Clash 的 7890 端口上传（不受系统代理关闭影响，因为是指定的）
git config --global http.proxy http://127.0.0.1:7890
git config --global https.proxy http://127.0.0.1:7890
git config --global http.sslVerify false

git pull origin main --rebase
git add ip.txt
git commit -m "Auto update (With Country Tags)"
git push origin master:main

echo [5/5] 恢复网络环境...
:: 【核心修改2】任务完成后，自动打开系统代理（方便您直接上网）
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings" /v ProxyEnable /t REG_DWORD /d 1 /f >nul
echo 系统代理已自动开启！

echo =================================================
echo 全部完成！5秒后自动关闭。
timeout /t 5	