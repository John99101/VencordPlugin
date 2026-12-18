@echo off
setlocal DisableDelayedExpansion
set "VP_INSTALL_SCRIPT=%~f0"
set "VP_INSTALL_MODE=%~1"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -Command "$s=[IO.File]::ReadAllText($env:VP_INSTALL_SCRIPT); $p=$s -split '(?m)^:POWERSHELL\r?$',2; & ([ScriptBlock]::Create($p[1]))"
set "VP_RESULT=%ERRORLEVEL%"
if /i not "%VP_INSTALL_MODE%"=="--check" pause
exit /b %VP_RESULT%

:POWERSHELL
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$packageUrl = 'https://api.github.com/repos/John99101/VencordPlugin/contents/VencordPlugin-Windows.zip?ref=main'
$installerUrl = 'https://github.com/Vencord/Installer/releases/latest/download/VencordInstallerCli.exe'
$headers = @{ Accept = 'application/vnd.github.raw+json'; 'User-Agent' = 'VencordPlugin-Windows-Installer' }

$mutex = [Threading.Mutex]::new($false, 'Local\VencordPluginInstaller')
$ownsLock = $false
$stage = $null
$exitCode = 0
try {
    try { $ownsLock = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $ownsLock = $true }
    if (!$ownsLock) { throw 'Another VencordPlugin installer is already running.' }
    if ($env:VP_INSTALL_MODE -and $env:VP_INSTALL_MODE -ne '--check') { throw 'Supported option: --check' }

    $root = Join-Path $env:LOCALAPPDATA 'VencordPlugin'
    $stage = Join-Path $root ('staging-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    $zip = Join-Path $stage 'VencordPlugin-Windows.zip'
    Write-Host 'Downloading VencordPlugin from GitHub...'
    Invoke-WebRequest -UseBasicParsing -Uri $packageUrl -Headers $headers -OutFile $zip

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, (Join-Path $stage 'package'))
    $nextDist = Join-Path $stage 'package\VencordPlugin\Vencord\dist'
    foreach ($file in 'patcher.js', 'preload.js', 'renderer.js', 'renderer.css') {
        if (!(Test-Path -LiteralPath (Join-Path $nextDist $file) -PathType Leaf)) { throw "The download is missing $file." }
    }
    $renderer = [IO.File]::ReadAllText((Join-Path $nextDist 'renderer.js'))
    if (!$renderer.Contains('// Updater Disabled: true') -or !$renderer.Contains('FriendCalls')) {
        throw 'The downloaded build does not match VencordPlugin.'
    }

    if ($env:VP_INSTALL_MODE -eq '--check') {
        Write-Host 'Download and build validation passed.'
    } else {
        while (Get-Process -Name Discord,DiscordPTB,DiscordCanary -ErrorAction SilentlyContinue) {
            [void](Read-Host 'Quit Discord from the Windows system tray, then press Enter')
        }
        $installer = Join-Path $stage 'VencordInstallerCli.exe'
        Write-Host 'Downloading the official Vencord installer...'
        Invoke-WebRequest -UseBasicParsing -Uri $installerUrl -UserAgent 'VencordPlugin-Windows-Installer' -OutFile $installer

        $vencord = Join-Path $root 'Vencord'
        New-Item -ItemType Directory -Path $vencord -Force | Out-Null
        $dist = Join-Path $vencord 'dist'
        $backup = Join-Path $vencord 'dist.previous'
        if ([IO.Directory]::Exists($backup)) {
            if ([IO.Directory]::Exists($dist)) { [IO.Directory]::Move($dist, (Join-Path $stage 'unconfirmed-dist')) }
            [IO.Directory]::Move($backup, $dist)
        }
        if ([IO.Directory]::Exists($dist)) { [IO.Directory]::Move($dist, $backup) }
        $activated = $false
        try {
            [IO.Directory]::Move($nextDist, $dist)
            $activated = $true
            $env:VENCORD_USER_DATA_DIR = $vencord
            $env:VENCORD_DEV_INSTALL = '1'
            & $installer --install --branch auto
            if ($LASTEXITCODE -ne 0) { throw "The Vencord installer exited with code $LASTEXITCODE." }
        } catch {
            if ($activated) { [IO.Directory]::Move($dist, (Join-Path $stage 'failed-dist')) }
            if ([IO.Directory]::Exists($backup)) { [IO.Directory]::Move($backup, $dist) }
            throw
        }
        if ([IO.Directory]::Exists($backup)) { [IO.Directory]::Move($backup, (Join-Path $stage 'old-dist')) }
        Write-Host 'VencordPlugin is installed. Open Discord to use it.'
        Write-Host 'Run this BAT again whenever you want to update or reinstall.'
    }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    $exitCode = 1
} finally {
    if ($stage -and (Test-Path -LiteralPath $stage)) {
        $resolvedStage = (Resolve-Path -LiteralPath $stage).ProviderPath
        if ($resolvedStage -eq $stage -and [IO.Path]::GetDirectoryName($resolvedStage) -eq $root) {
            Remove-Item -LiteralPath $resolvedStage -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    if ($ownsLock) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
exit $exitCode
