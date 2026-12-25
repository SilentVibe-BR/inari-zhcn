<#
  安装 INARI 简体中文补丁：备份原文件，再把补丁文件复制进游戏目录。
  不会联网，也不会改动存档。

  用法：
    powershell -ExecutionPolicy Bypass -File tools\install.ps1
    powershell -ExecutionPolicy Bypass -File tools\install.ps1 -Game "E:\SteamLibrary\steamapps\common\INARI Playtest"
#>
param([string]$Game)

$ErrorActionPreference = "Stop"

# 脚本既能在仓库里（tools\，输入 build\），也能在发布包里（根目录，输入 files\）
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (Test-Path (Join-Path $here "files")) { $root = $here }
elseif (Test-Path (Join-Path $here "build")) { $root = $here }
else { $root = Split-Path -Parent $here }
$src = if (Test-Path (Join-Path $root "files")) { Join-Path $root "files" } else { Join-Path $root "build" }
$bak = if (Test-Path (Join-Path $root "files")) { Join-Path $root "备份" } else { Join-Path $root "backup" }

$names = @(
    "localization-locales_assets_all.bundle",
    "localization-string-tables-korean(ko)_assets_all.bundle",
    "localization-assets-korean(ko)_assets_all.bundle"
)
$all = $names + "catalog.bin"

# 原版文件指纹（Playtest 2026-12-24 更新版 BuildID 27645122）。只用于提示"当前文件是否还是原版"，不会阻断安装。
$vanilla = @{
    "catalog.bin"                                              = "3D20DD3589EBF1935FED2B6A9F2366FE19D311E81A5749082A1E58B1516916AE"
    "localization-assets-korean(ko)_assets_all.bundle"         = "85A5D2F584CE19AE588679F7A3F68F462B476818FB49BD016DB20E0A2BBDD5C5"
    "localization-locales_assets_all.bundle"                   = "884E52F3C34DF842418FAB64ED7916234B50636F32F9B61776BDDC3D723DDE65"
    "localization-string-tables-korean(ko)_assets_all.bundle"  = "B64B5DB4D8B4D7C460612C5D66EB05025994207D2EE5BF0467A7B36F8DA437C3"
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

function Get-Sha256($path) {
    # 用 .NET 直接算，避免精简版 PowerShell 缺 Get-FileHash 的情况
    $sha = [Security.Cryptography.SHA256]::Create()
    $fs = [IO.File]::OpenRead($path)
    try { $bytes = $sha.ComputeHash($fs) }
    finally { $fs.Dispose(); $sha.Dispose() }
    return ([BitConverter]::ToString($bytes) -replace "-", "")
}

# ---------- 1. 定位游戏 ----------
if (-not $Game) { $Game = Get-InariGameFromSteam }
if (-not $Game) { $Game = Read-Host "没有自动找到游戏，请输入安装目录（含 Inari.exe 的那层文件夹）" }
$Game = $Game.Trim().Trim('"').TrimEnd('\')
if (-not (Test-Path (Join-Path $Game "Inari.exe"))) {
    Write-Host "路径无效：$Game 里没有 Inari.exe" -ForegroundColor Red
    Read-Host "按回车退出"; exit 1
}

$aa  = Join-Path $Game "Inari_Data\StreamingAssets\aa"
$sub = Join-Path $aa "StandaloneWindows64"
if (-not (Test-Path $sub)) {
    Write-Host "路径不正确：$sub 不存在，游戏版本可能已变更" -ForegroundColor Red
    Read-Host "按回车退出"; exit 1
}

# ---------- 2. 检查补丁文件 ----------
$missing = @($all | Where-Object { -not (Test-Path (Join-Path $src $_)) })
if ($missing.Count -gt 0) {
    Write-Host "缺少补丁文件：$($missing -join '、')" -ForegroundColor Red
    if ($src -like "*\build") {
        Write-Host "build\ 是空的，请先生成：python tools\build_patch.py --game `"$Game`"" -ForegroundColor Yellow
    }
    Read-Host "按回车退出"; exit 1
}

# ---------- 3. 备份原文件（已备份过就跳过） ----------
New-Item -ItemType Directory -Force -Path $bak | Out-Null
$suspect = @()
foreach ($n in $names) {
    $target = Join-Path $sub $n
    $save   = Join-Path $bak $n
    if (-not (Test-Path $target)) { continue }
    if (Test-Path $save) { continue }
    if ($vanilla.ContainsKey($n) -and (Get-Sha256 $target) -ne $vanilla[$n]) { $suspect += $n }
    Copy-Item -LiteralPath $target -Destination $save -Force
}
if (-not (Test-Path (Join-Path $bak "catalog.bin")) -and (Test-Path (Join-Path $aa "catalog.bin"))) {
    if ((Get-Sha256 (Join-Path $aa "catalog.bin")) -ne $vanilla["catalog.bin"]) { $suspect += "catalog.bin" }
    Copy-Item -LiteralPath (Join-Path $aa "catalog.bin") -Destination (Join-Path $bak "catalog.bin") -Force
}

if ($suspect.Count -gt 0) {
    Write-Host ""
    Write-Host "注意：下面这些文件与 Playtest 原版指纹不一致：" -ForegroundColor Yellow
    $suspect | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
    Write-Host "可能已经装过补丁，或者游戏更新过。现在备份的是「当前文件」，卸载只会还原到这一步。" -ForegroundColor Yellow
    Write-Host "如果游戏更新了，建议先在 Steam 里「验证文件完整性」再安装。" -ForegroundColor Yellow
    $ans = Read-Host "仍要继续吗？(y/N)"
    if ($ans -ne "y") { Write-Host "已取消。"; Read-Host "按回车退出"; exit 1 }
}

# ---------- 4. 复制并逐个校验 ----------
try {
    foreach ($n in $names) { Copy-Item -LiteralPath (Join-Path $src $n) -Destination (Join-Path $sub $n) -Force }
    Copy-Item -LiteralPath (Join-Path $src "catalog.bin") -Destination (Join-Path $aa "catalog.bin") -Force
} catch {
    Write-Host "复制失败：$($_.Exception.Message)" -ForegroundColor Red
    Write-Host "如果游戏在 Program Files 下，请右键以管理员身份运行 PowerShell 再试。" -ForegroundColor Yellow
    Read-Host "按回车退出"; exit 1
}

$bad = @()
foreach ($n in $names) {
    if ((Get-Sha256 (Join-Path $sub $n)) -ne (Get-Sha256 (Join-Path $src $n))) { $bad += $n }
}
if ((Get-Sha256 (Join-Path $aa "catalog.bin")) -ne (Get-Sha256 (Join-Path $src "catalog.bin"))) { $bad += "catalog.bin" }
if ($bad.Count -gt 0) {
    Write-Host "校验失败：$($bad -join '、') 没有正确写入，请检查磁盘权限或杀软拦截。" -ForegroundColor Red
    Read-Host "按回车退出"; exit 1
}

Write-Host ""
Write-Host "安装完成，4 个文件已校验通过。" -ForegroundColor Green
Write-Host "启动游戏后点【语言】切到【简体中文】（循环切换，多点几下）。" -ForegroundColor Green
Write-Host "原文件已备份到：$bak"
Read-Host "按回车退出"