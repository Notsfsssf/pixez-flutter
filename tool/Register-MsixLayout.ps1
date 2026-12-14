#Requires -Version 5.1
<#
.SYNOPSIS
    自动生成并注册散装（未打包）MSIX 目录中的 AppxManifest.xml，用于本地调试。
.EXAMPLE
    .\tool\Register-MsixLayout.ps1
    .\tool\Register-MsixLayout.ps1 -Configuration Release
#>
[CmdletBinding()]
param(
    [Parameter()]
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Debug'
)

$ErrorActionPreference = 'Stop'

$runnerDir = Join-Path "build\windows\x64\runner" $Configuration
$manifestPath = Join-Path $runnerDir 'AppxManifest.xml'

if (-not (Test-Path $runnerDir)) {
    throw "未找到构建输出目录: $runnerDir，请先执行 flutter build windows --$($Configuration.ToLower())。"
}

Write-Host "正在生成 $Configuration 散装 MSIX 清单..."
$msixArgs = @(
    'run',
    'msix:build',
    '--build-windows=false',
    '--install-certificate=false'
)
if ($Configuration -eq 'Debug') {
    $msixArgs += '--debug'
}

& dart @msixArgs
if ($LASTEXITCODE -ne 0) {
    throw "msix:create 执行失败，退出码: $LASTEXITCODE"
}

if (-not (Test-Path $manifestPath)) {
    throw "未找到生成的 AppxManifest.xml: $manifestPath"
}

$resolved = (Resolve-Path $manifestPath).Path
Write-Host "正在注册散装 MSIX: $resolved"
Add-AppxPackage -Register $resolved -ForceApplicationShutdown -ForceUpdateFromAnyVersion
Write-Host "注册完成。"
