<#
  卸载 INARI 简体中文补丁：把备份的原文件还原回游戏目录。

  用法：
    powershell -ExecutionPolicy Bypass -File tools\uninstall.ps1
    powershell -ExecutionPolicy Bypass -File tools\uninstall.ps1 -Game "E:\SteamLibrary\steamapps\common\INARI Playtest"
#>
param([string]$Game)

$ErrorActionPreference = "Stop"

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (Test-Path (Join-Path $here "files")) { $root = $here }
elseif (Test-Path (Join-Path $here "build")) { $root = $here }
else { $root = Split-Path -Parent $here }
$bak  = if (Test-Path (Join-Path $root "files")) { Join-Path $root "备份" } else { Join-Path $root "backup" }

$names = @(
    "localization-locales_assets_all.bundle",
    "localization-string-tables-korean(ko)_assets_all.bundle",
    "localization-assets-korean(ko)_assets_all.bundle"
)

function Get-Sha256($path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $fs = [IO.File]::OpenRead($path)
    try { $bytes = $sha.ComputeHash($fs) }
    finally { $fs.Dispose(); $sha.Dispose() }
    return ([BitConverter]::ToString($bytes) -replace "-", "")
}

function Get-InariGameFromSteam {
    $steam = $null
    foreach ($k in "HKCU:\Software\Valve\Steam", "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam", "HKLM:\SOFTWARE\Valve\Steam") {
        if (-not (Test-Path $k)) { continue }
        $p = Get-ItemProperty $k -ErrorAction SilentlyContinue
        if ($p.SteamPath) { $steam = $p.SteamPath; break }
        if ($p.InstallPath) { $steam = $p.InstallPath; break }
    }
    if (-not $steam) { return $null }

    $libs = @($steam)
    $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
    if (Test-Path $vdf) {
        $text = Get-Content -LiteralPath $vdf -Raw
        foreach ($m in [regex]::Matches($text, '"path"\s+"([^"]+)"')) {
            $libs += ($m.Groups[1].Value -replace '\\\\', '\')
        }
    }
    foreach ($lib in $libs) {
        $g = Join-Path $lib "steamapps\common\INARI Playtest"
        if (Test-Path (Join-Path $g "Inari.exe")) { return $g }
    }
    return $null
}

if (-not (Test-Path $bak)) {
    Write-Host "没有找到备份目录：$bak" -ForegroundColor Red
    Write-Host "如果游戏已经因为其它原因被改动，可以在 Steam 里右键游戏 → 属性 → 已安装文件 → 验证文件完整性来还原。" -ForegroundColor Yellow
    Read-Host "按回车退出"; exit 1
}

if (-not $Game) { $Game = Get-InariGameFromSteam }
if (-not $Game) { $Game = Read-Host "没有自动找到游戏，请输入安装目录（含 Inari.exe 的那层文件夹）" }
$Game = $Game.Trim().Trim('"').TrimEnd('\')
if (-not (Test-Path (Join-Path $Game "Inari.exe"))) {
    Write-Host "路径无效：$Game 里没有 Inari.exe" -ForegroundColor Red
    Read-Host "按回车退出"; exit 1
}

$aa  = Join-Path $Game "Inari_Data\StreamingAssets\aa"
$sub = Join-Path $aa "StandaloneWindows64"

$done = 0
foreach ($n in $names) {
    $b = Join-Path $bak $n
    if (Test-Path $b) {
        Copy-Item -LiteralPath $b -Destination (Join-Path $sub $n) -Force
        $done++
    }
}
$catalogBak = Join-Path $bak "catalog.bin"
if (Test-Path $catalogBak) {
    Copy-Item -LiteralPath $catalogBak -Destination (Join-Path $aa "catalog.bin") -Force
}

if ($done -eq 0) {
    Write-Host "备份目录里没有可用的原文件。" -ForegroundColor Red
    Read-Host "按回车退出"; exit 1
}

Write-Host ""
Write-Host "已恢复 $done 个资源包和 catalog.bin。" -ForegroundColor Green
if (Test-Path (Join-Path $aa "catalog.bin")) {
    $h = Get-Sha256 (Join-Path $aa "catalog.bin")
    if ($h -eq "3D20DD3589EBF1935FED2B6A9F2366FE19D311E81A5749082A1E58B1516916AE") {
        Write-Host "catalog.bin 与 Playtest 原版指纹一致，还原成功。" -ForegroundColor Green
    } else {
        Write-Host "catalog.bin 与原版指纹不同，可能备份来自其它游戏版本。" -ForegroundColor Yellow
    }
}
Read-Host "按回车退出"