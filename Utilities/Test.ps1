[CmdletBinding()]
param(
    [string]$testsDir       = "$PSScriptRoot\..\Tests",
    [string]$compiler       = "$autoHotkeyDir\Compiler\Ahk2Exe.exe",
    [switch]$buildTests     = $false
)

$ErrorActionPreference = 'Stop'

if ($buildTests) {
    $tests = Get-ChildItem $testsDir -filter *.ahk | Select -Expand FullName
    if (!$tests.Length) {
        Write-Error "sources not found in `"$testsDir`"" -CategoryActivity 'Build tests' -category 'InvalidData'
    }
    
    ForEach($path in $tests) {
        Write-Host "Build `"$path`"" -f DarkGray
        &$compiler /in $path /silent | Out-Null
    }
}

$tests = Get-ChildItem $testsDir -filter *.exe | Select -Expand FullName
if (!$tests.Length) {
    Write-Error "builds not found in `"$testsDir`"" -CategoryActivity 'Run tests' -category 'InvalidData'
}

ForEach($path in $tests) {
    & $path | Out-String
}