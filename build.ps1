# Builds VencordPlugin-Windows.zip: Vencord (pinned version) plus every plugin folder in .\src.
# Run: powershell -ExecutionPolicy Bypass -File build.ps1   (needs Git and Node.js)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

# Vencord 1.15.22, the version these plugins are tested with. Change it only after testing a newer one.
$vencordCommit = 'd2ca11f59747f1c4fb7c10a3fee62c2ef40186f2'
$repo = $PSScriptRoot
$work = Join-Path $repo '.build'
$vencord = Join-Path $work 'Vencord'

function Invoke-Tool([string]$exe, [string[]]$arguments) {
    & $exe @arguments
    if ($LASTEXITCODE -ne 0) { throw "'$exe $($arguments -join ' ')' failed with exit code $LASTEXITCODE." }
}

$plugins = @(Get-ChildItem -LiteralPath (Join-Path $repo 'src') -Directory)
if (!$plugins) { throw 'No plugin folders found in src.' }

Write-Host "Getting Vencord $($vencordCommit.Substring(0, 7))..."
if (!(Test-Path -LiteralPath (Join-Path $vencord '.git'))) {
    Invoke-Tool git @('clone', '--quiet', 'https://github.com/Vendicated/Vencord.git', $vencord)
}
Invoke-Tool git @('-C', $vencord, 'checkout', '--quiet', '--force', $vencordCommit)
# Only touches .build\Vencord: removes old plugins and old build output, keeps downloaded packages.
Invoke-Tool git @('-C', $vencord, 'clean', '-fdxq', '-e', 'node_modules')

$userPlugins = Join-Path $vencord 'src\userplugins'
New-Item -ItemType Directory -Path $userPlugins -Force | Out-Null
foreach ($plugin in $plugins) { Copy-Item -LiteralPath $plugin.FullName -Destination $userPlugins -Recurse }
Write-Host "Plugins: $($plugins.Name -join ', ')"

$pnpm = 'pnpm@' + ((Get-Content -LiteralPath (Join-Path $vencord 'package.json') -Raw | ConvertFrom-Json).packageManager -replace '^pnpm@', '')
Push-Location $vencord
try {
    Invoke-Tool npx.cmd @('--yes', $pnpm, 'install', '--frozen-lockfile')
    Invoke-Tool npx.cmd @('--yes', $pnpm, 'build', '--dev', '--disable-updater')
} finally { Pop-Location }

$renderer = [IO.File]::ReadAllText((Join-Path $vencord 'dist\renderer.js'))
foreach ($plugin in $plugins) {
    $name = [regex]::Match([IO.File]::ReadAllText((Join-Path $plugin.FullName 'index.tsx')), 'name:\s*"([^"]+)"').Groups[1].Value
    if (!$name -or !$renderer.Contains($name)) { throw "The build does not contain the plugin in src\$($plugin.Name)." }
}

# Adds every file under $folder to $zip as $prefix/<relative path>, with "/" separators
# (Windows PowerShell's own zip functions write "\", which other unzip tools misread).
function Add-ZipFolder($zip, [string]$folder, [string]$prefix) {
    $base = (Resolve-Path -LiteralPath $folder).ProviderPath.TrimEnd('\') + '\'
    foreach ($file in Get-ChildItem -LiteralPath $folder -Recurse -File -Force) {
        $name = $prefix + $file.FullName.Substring($base.Length).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $name, 'Optimal')
    }
}

Write-Host 'Packing...'
$package = Join-Path $work 'package'
if (Test-Path -LiteralPath $package) { Remove-Item -LiteralPath $package -Recurse -Force }
New-Item -ItemType Directory -Path $package -Force | Out-Null

# GPL: ship the matching source = Vencord's own files at this commit plus the plugins.
$sourceZip = Join-Path $package 'Vencord-Source.zip'
Invoke-Tool git @('-C', $vencord, 'archive', '--format=zip', "--output=$sourceZip", 'HEAD')
$zip = [IO.Compression.ZipFile]::Open($sourceZip, 'Update')
try { Add-ZipFolder $zip $userPlugins 'src/userplugins/' } finally { $zip.Dispose() }

$date = Get-Date -Format 'MMMM d, yyyy'
@"
VencordPlugin for Discord Desktop (Windows)

Vibe-coded with AI assistance. Use at your own risk.
Review the source code before using the installer or plugins.

Install or update with Install VencordPlugin.bat from:
https://github.com/John99101/VencordPlugin

Plugins: $($plugins.Name -join ', ')

Vencord build: $vencordCommit
Modified on ${date}: adds the plugins above and builds with the Vencord
updater disabled. The BAT handles updates for this custom build.

Vencord-Source.zip contains the matching source, GPL license, lockfile,
and upstream build scripts. To rebuild with Node.js and pnpm:
    pnpm install --frozen-lockfile
    pnpm build --dev --disable-updater
"@ | Set-Content -LiteralPath (Join-Path $package 'README.txt') -Encoding utf8

$output = Join-Path $repo 'VencordPlugin-Windows.zip'
if (Test-Path -LiteralPath $output) { Remove-Item -LiteralPath $output -Force }
$zip = [IO.Compression.ZipFile]::Open($output, 'Create')
try {
    foreach ($name in 'README.txt', 'Vencord-Source.zip') {
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $package $name), "VencordPlugin/$name", 'Optimal')
    }
    Add-ZipFolder $zip (Join-Path $vencord 'dist') 'VencordPlugin/Vencord/dist/'
} finally { $zip.Dispose() }
Write-Host "Done: $output"
Write-Host 'Commit and push VencordPlugin-Windows.zip so the install BAT downloads the new build.'
