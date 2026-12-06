<#
.SYNOPSIS
    Checks that every module's .vcxproj follows the shared setup, so a project made from
    Visual Studio's "New Project" template is caught before it breaks a build.

.DESCRIPTION
    Runs first in CI (.github/workflows/build.yml). Run it locally with:
        powershell -ExecutionPolicy Bypass -File tools\Check-Projects.ps1
    Exits with 1 and lists every problem it finds.
#>
$ErrorActionPreference = 'Stop'

$root    = Split-Path -Parent $PSScriptRoot
$slnPath = Join-Path $root 'SteamWand.sln'
$script:problemCount = 0

function Report([string]$File, [string]$Message) {
    $script:problemCount++
    $rel = $File.Substring($root.Length).TrimStart('\', '/') -replace '\\', '/'
    if ($env:GITHUB_ACTIONS -eq 'true') {
        Write-Host "::error file=${rel}::$Message"
    } else {
        Write-Host "$rel" -ForegroundColor Red -NoNewline
        Write-Host ": $Message"
    }
}

# One project per module folder: SteamWand\<module>\*.vcxproj
$projects = Get-ChildItem -Path (Join-Path $root 'SteamWand') -Directory |
    ForEach-Object { Get-ChildItem -Path $_.FullName -Filter '*.vcxproj' -File }

$fix = 'Compare with SteamWand/math/SteamWandMath.vcxproj, or recreate the module with new-module.cmd.'

foreach ($proj in $projects) {
    $text = [System.IO.File]::ReadAllText($proj.FullName)

    foreach ($m in [regex]::Matches($text, '<PlatformToolset>([^<]*)</PlatformToolset>')) {
        if ($m.Groups[1].Value -ne '$(DefaultPlatformToolset)') {
            Report $proj.FullName "PlatformToolset is hardcoded to '$($m.Groups[1].Value)'. Use `$(DefaultPlatformToolset) so it builds with any Visual Studio. $fix"
        }
    }
    if ($text -match '<LanguageStandard>') {
        Report $proj.FullName "Sets LanguageStandard itself. Remove it: SteamWand.Windows.props sets stdcpplatest for every module (stdcpp23 doesn't exist in VS 2019). $fix"
    }
    if ($text -match '<WindowsTargetPlatformVersion>') {
        Report $proj.FullName "Sets WindowsTargetPlatformVersion. Remove it: Directory.Build.props picks the newest installed Windows SDK. $fix"
    }
    if ($text -match '<ProjectConfiguration Include="[^"]*\|Win32"') {
        Report $proj.FullName "Has Win32 configurations. The solution is x64 only; remove them. $fix"
    }
    if ($text -notmatch '<Import Project="\.\.\\\.\.\\SteamWand\.Windows\.props"\s*/>') {
        Report $proj.FullName "Doesn't import ..\..\SteamWand.Windows.props, so it misses the shared compiler settings. $fix"
    }
    if ($text -match '<(OutDir|IntDir)>') {
        Report $proj.FullName "Sets OutDir/IntDir itself. Remove it: SteamWand.Windows.props puts every module's output in bin\ and obj\. $fix"
    }
}

# Every module is in the solution, builds in both configurations, and every solution entry exists
$sln = [System.IO.File]::ReadAllText($slnPath)
$slnProjects = [regex]::Matches($sln, 'Project\("\{[^}]+\}"\)\s*=\s*"([^"]+)",\s*"([^"]+\.vcxproj)",\s*"(\{[^}]+\})"')

$inSln = @{}
foreach ($p in $slnProjects) {
    $path = Join-Path $root $p.Groups[2].Value
    $guid = [regex]::Escape($p.Groups[3].Value)
    $inSln[[System.IO.Path]::GetFullPath($path).ToLowerInvariant()] = $true

    if (-not (Test-Path $path)) {
        Report $slnPath "Lists $($p.Groups[1].Value) at $($p.Groups[2].Value), but that file doesn't exist."
    }
    foreach ($cfg in 'Debug', 'Release') {
        if ($sln -notmatch "(?i)$guid\.$cfg\|x64\.Build\.0") {
            Report $slnPath "$($p.Groups[1].Value) isn't set to build in $cfg|x64 (Configuration Manager: tick its Build box)."
        }
    }
}
foreach ($proj in $projects) {
    if (-not $inSln.ContainsKey($proj.FullName.ToLowerInvariant())) {
        Report $proj.FullName "Isn't in SteamWand.sln, so it never gets built. Add it with right-click Solution > Add > Existing Project."
    }
}

if ($script:problemCount -gt 0) {
    Write-Host ""
    Write-Host "$script:problemCount project problem(s) found." -ForegroundColor Red
    exit 1
}
Write-Host "All $(@($projects).Count) module projects follow the shared setup." -ForegroundColor Green
