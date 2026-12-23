[CmdletBinding()]
param(
    [string]$scriptPath     = "$PSScriptRoot\..\QuickSwitch.ahk",
    [string]$outDir         = "$PSScriptRoot\..\Releases",
    [string]$testsDir       = "$PSScriptRoot\..\Tests",
    [string]$scriptVersion  = "",
    [string]$sevenZip       = "C:\Program Files\7-Zip\7z.exe",
    [string]$autoHotkeyDir  = "C:\Program Files\AutoHotkey",
    [string]$compiler       = "$autoHotkeyDir\Compiler\Ahk2Exe.exe", 
    [switch]$test           = $true,
    [switch]$buildTests     = $true
)

$ErrorActionPreference = 'Stop'

$scriptBase =  Split-Path $scriptPath -leafBase
$scriptDir  =  Split-Path $scriptPath -parent
$outExe     =  Join-Path  $outDir "$scriptBase.exe"

$compileParams = @(
    '/in',     $scriptPath,
    '/out',    $outExe, 
    '/silent', 'verbose'
)

$zipParams  = @(
    'a',    # archive
    # '-bb1', # verbose output
    '-bso0', # disable non-error messages
    '-y',   # "yes" to all prompts (silent)
    '-aoa', # overwrite without prompts (silent)
    '-sae', # exact archive name
    '-mx=0' # no compression (to prevent antivirus and scan issues)
)

if (!(Test-Path -Literal $outDir)) {
    New-Item -ItemType Directory -Path $outDir | Out-Null
}
Set-Location $outDir

# --- Run tests to validate builds ---

if ($test) {
    & "$PSScriptRoot\Test.ps1" `
        $testsDir `
        $compiler `
        -BuildTests:$buildTests
}

# --- Release for each platform ---

$archives = [System.Collections.Generic.List[string]]@()

ForEach($bitness in @('64', '32')) {
    $interpreterPath = "{0}\AutoHotkeyU{1}.exe" -f `
        $autoHotkeyDir, $bitness

    & $compiler @compileParams /base $interpreterPath | Out-String

    if (!$scriptVersion) {
        $ver = (Get-Item $outExe).VersionInfo.FileVersion
        $scriptVersion = $ver -replace '(\.0)+$', ''
    }

    $archivePath = "{0}-{1}-x{2}.zip" -f `
        $scriptBase, $scriptVersion, $bitness

    & $sevenZip `
        @zipParams `
        $archivePath `
        "$outExe" `
        "$scriptDir\README.md" `
        "$scriptDir\Icons" `
        "$scriptDir\Favorites" |
        Out-String
    
    $archives.Add($archivePath)
}

# --- Archive source code ---

$archivePath = "{0}-{1}.zip" -f `
    $scriptBase, $scriptVersion

& $sevenZip `
    @zipParams `
    $archivePath `
    "$scriptPath" `
    "$scriptDir\README.md" `
    "$scriptDir\Icons" `
    "$scriptDir\Favorites" `
    "$scriptDir\Lib" |
    Out-String

$archives.Add($archivePath)

# --- Output hashes ---

ForEach($path in $archives) {
    Write-Host $path (Get-FileHash $path -Algorithm SHA256).hash
}

$artifact = Split-Path $archivePath -leafBase
"artifact=$artifact" >> $env:GITHUB_ENV

Remove-Item $outExe
