# 執行後端測試：Cloudflare Worker（vitest）和 Firestore 安全規則（Firebase 模擬器）。
#
# 為什麼要先複製到暫存資料夾：專案路徑含中文（「iOS期末專題」）時，
# Windows 上的 Node 22.11 載入 node_modules 裡的套件會直接當掉（0xC0000005），
# 所以複製到只有英文的路徑再安裝和執行。路徑只有英文時，也可以直接在 worker/ 或 firestore-tests/ 執行 npm test。
#
# 需要：Node.js、Java 21 以上（Firebase 模擬器用）
# 用法：pwsh scripts/test-backend.ps1 [-WorkerOnly] [-RulesOnly]

param(
    [switch]$WorkerOnly,
    [switch]$RulesOnly
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$workRoot = Join-Path ([System.IO.Path]::GetTempPath()) "gp-backend"

function Copy-Folder([string]$name) {
    $destination = Join-Path $workRoot $name
    if (Test-Path $destination) { Remove-Item -Recurse -Force $destination -Confirm:$false }
    New-Item -ItemType Directory -Force $destination | Out-Null
    # robocopy 的結束代碼 0 到 7 都代表成功
    robocopy (Join-Path $projectRoot $name) $destination /E /XD node_modules .wrangler dist /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "複製 $name 失敗（robocopy $LASTEXITCODE）" }
    return $destination
}

function Invoke-Checked([string]$description, [scriptblock]$command) {
    Write-Host "==> $description" -ForegroundColor Cyan
    & $command
    if ($LASTEXITCODE -ne 0) { throw "$description 失敗（結束代碼 $LASTEXITCODE）" }
}

New-Item -ItemType Directory -Force $workRoot | Out-Null

if (-not $RulesOnly) {
    $worker = Copy-Folder "worker"
    Push-Location $worker
    try {
        Invoke-Checked "安裝 Worker 套件" { npm ci --no-fund --no-audit }
        Invoke-Checked "Worker 型別檢查" { npm run typecheck }
        Invoke-Checked "Worker 測試" { npm test }
    } finally {
        Pop-Location
    }
}

if (-not $WorkerOnly) {
    $rules = Copy-Folder "firestore-tests"
    foreach ($file in "firebase.json", "firestore.rules", "firestore.indexes.json") {
        Copy-Item (Join-Path $projectRoot $file) $workRoot -Force
    }
    Push-Location $rules
    try {
        $env:FIREBASE_CLI_DISABLE_UPDATE_CHECK = "true"
        Invoke-Checked "安裝規則測試套件" { npm ci --no-fund --no-audit }
        Invoke-Checked "Firestore 規則測試（模擬器）" { npm test }
    } finally {
        Pop-Location
    }
}

Write-Host "==> 後端測試全部通過" -ForegroundColor Green
