Write-Host "--- 开始分析数据 ---" -ForegroundColor Cyan 
$csv = Import-Csv "result.csv" -Header A,B,C,D,E,Speed,Region -Encoding Default | Select-Object -Skip 1 
Write-Host "读取到数据行数: $($csv.Count)" 
 
$candidates = @() 
foreach ($row in $csv) { 
    $speed = 0 
    try { $speed = [double]$row.Speed } catch {} 
    if ($speed -gt 0) { 
        $obj = New-Object PSObject -Property @{ IP = $row.A; Speed = $speed; Region = $row.Region } 
        $candidates += $obj 
    } 
} 
Write-Host "有效节点数: $($candidates.Count)" -ForegroundColor Yellow 
 
# 1. Top 5 
$top5 = $candidates | Sort-Object Speed -Descending | Select-Object -First 5 
if ($top5) { $finalList += $top5; Write-Host "Top5: 找到 $($top5.Count) 个" } 
 
# 2. 美国 (关键词 US,SJC,LAX,SEA) 
