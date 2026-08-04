<#
.SYNOPSIS
    生成 seal_app 发布所需的图片资源包（assets/seal_bundle/seal_images.zip）。

.DESCRIPTION
    篆书图片是三个项目共用的资产，唯一真源是 seal_admin（images/ + seal_characters.db）。
    本脚本把 seal_admin 的图片打包为 App 运行所需的 zip，并可选择同步最新字库 DB。
    生成的 zip 已加入 .gitignore，构建 APK 之前必须先运行本脚本。

.PARAMETER ImagesDir
    篆书图片源目录，默认 ../seal_admin/images（与 seal_app 同级目录）。

.PARAMETER DbPath
    字库 DB 源文件，默认 ../seal_admin/seal_characters.db；与 -SyncDb 配合使用。

.PARAMETER SyncDb
    同时把最新 DB 同步到 assets/db/seal_characters.db。
#>
param(
    [string]$ImagesDir,
    [string]$DbPath,
    [switch]$SyncDb
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$sibling = Split-Path -Parent $root   # 三个仓库放在同一目录下（如 D:\xuanchongzi）

if (-not $ImagesDir) { $ImagesDir = Join-Path $sibling 'seal_admin\images' }
if (-not $DbPath)    { $DbPath    = Join-Path $sibling 'seal_admin\seal_characters.db' }

$bundleDir = Join-Path $root 'assets\seal_bundle'
$zipPath   = Join-Path $bundleDir 'seal_images.zip'
$dbDest    = Join-Path $root 'assets\db\seal_characters.db'

if (-not (Test-Path $ImagesDir)) {
    throw "图片源目录不存在: $ImagesDir（可用 -ImagesDir 指定）"
}

New-Item -ItemType Directory -Force -Path $bundleDir | Out-Null

# --- 打包图片为 zip（扁平结构，仅 *.webp） ---
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$webpCount = @(Get-ChildItem -Path $ImagesDir -Filter *.webp -File).Count
if ($webpCount -eq 0) { throw "图片源目录中没有 .webp 文件: $ImagesDir" }

if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
[System.IO.Compression.ZipFile]::CreateFromDirectory(
    $ImagesDir,
    $zipPath,
    [System.IO.Compression.CompressionLevel]::Optimal,
    $false
)

$zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
try { $entryCount = $zip.Entries.Count } finally { $zip.Dispose() }
$zipSize = [math]::Round((Get-Item $zipPath).Length / 1MB, 1)
Write-Host "已生成: $zipPath"
Write-Host "图片: $webpCount 张，zip 条目: $entryCount，大小: $zipSize MB"

# --- 可选：同步最新 DB ---
if ($SyncDb) {
    if (-not (Test-Path $DbPath)) {
        throw "字库 DB 源不存在: $DbPath（可用 -DbPath 指定）"
    }
    Copy-Item -Path $DbPath -Destination $dbDest -Force
    Write-Host "已同步字库 DB: $DbPath -> $dbDest"
} else {
    Write-Host "提示: 使用 -SyncDb 可同时把最新字库 DB 同步到 assets/db/（默认保留仓库内置 DB）"
}