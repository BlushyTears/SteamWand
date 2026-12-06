<#
.SYNOPSIS
    Adds a new SteamWand module: a folder under SteamWand\, a project set up exactly like
    the existing modules, and the entries in SteamWand.sln.

.DESCRIPTION
    Don't make modules with Visual Studio's "Add > New Project" dialog. Its template hardcodes
    the compiler version (v143) and the C++ standard (stdcpp23), adds Win32 configurations and
    skips SteamWand.Windows.props. That builds on your machine but breaks the VS 2019 CI job,
    and anyone who opens the solution with a different Visual Studio.

    Usually run through new-module.cmd in the repo root, which works even when PowerShell
    scripts are blocked on the machine.

.EXAMPLE
    new-module.cmd audio
    Console app (its own main(), like math and physics) in SteamWand\audio\SteamWandAudio.vcxproj

.EXAMPLE
    new-module.cmd Networking -Library
    Static library (like rendering) in SteamWand\networking\SteamWandNetworking.vcxproj
#>
[CmdletBinding()]
param(
    # Module name, e.g. "audio" or "DataLayout". Folder is the lowercase name,
    # project is "SteamWand" + the name with its first letter capitalized.
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Name,

    # Make a static library (linked into other projects) instead of a console app.
    [switch]$Library
)

$ErrorActionPreference = 'Stop'

$root    = Split-Path -Parent $PSScriptRoot
$slnPath = Join-Path $root 'SteamWand.sln'
$utf8    = New-Object System.Text.UTF8Encoding $false

function Write-CrlfFile([string]$Path, [string]$Text) {
    $Text = ($Text -replace "`r?`n", "`r`n").TrimEnd() + "`r`n"
    [System.IO.File]::WriteAllText($Path, $Text, $utf8)
}

# ---- Names ---------------------------------------------------------------------------------

$Name = $Name.Trim()
if ($Name -match '^SteamWand(.+)$') { $Name = $Matches[1] }
if ($Name -notmatch '^[A-Za-z][A-Za-z0-9]*$') {
    throw "Module name '$Name' must start with a letter and contain only letters and digits."
}

$pascal  = $Name.Substring(0, 1).ToUpperInvariant() + $Name.Substring(1)
$folder  = $Name.ToLowerInvariant()
$project = "SteamWand$pascal"
$dir     = Join-Path (Join-Path $root 'SteamWand') $folder
$guid    = [guid]::NewGuid().ToString('B').ToUpperInvariant()

if (Test-Path $dir) { throw "SteamWand\$folder already exists." }

$sln = [System.IO.File]::ReadAllText($slnPath)
if ($sln -match ('"' + [regex]::Escape($project) + '"')) { throw "$project is already in SteamWand.sln." }

# ---- Project file --------------------------------------------------------------------------

if ($Library) {
    $configType = 'StaticLibrary'
    $defines    = '_WINDOWS'
    $link       = ''
    $sourceFile = "$pascal.cpp"
} else {
    $configType = 'Application'
    $defines    = '_CONSOLE'
    $link       = @"

    <Link>
      <SubSystem>Console</SubSystem>
    </Link>
"@
    $sourceFile = 'Main.cpp'
}
$headerFile = "$pascal.h"

$vcxproj = @"
<?xml version="1.0" encoding="utf-8"?>
<Project DefaultTargets="Build" xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <ItemGroup Label="ProjectConfigurations">
    <ProjectConfiguration Include="Debug|x64">
      <Configuration>Debug</Configuration>
      <Platform>x64</Platform>
    </ProjectConfiguration>
    <ProjectConfiguration Include="Release|x64">
      <Configuration>Release</Configuration>
      <Platform>x64</Platform>
    </ProjectConfiguration>
  </ItemGroup>
  <PropertyGroup Label="Globals">
    <VCProjectVersion>17.0</VCProjectVersion>
    <Keyword>Win32Proj</Keyword>
    <ProjectGuid>$guid</ProjectGuid>
    <ProjectName>$project</ProjectName>
    <RootNamespace>$project</RootNamespace>
    <PreferredToolArchitecture>x64</PreferredToolArchitecture>
  </PropertyGroup>
  <Import Project="`$(VCTargetsPath)\Microsoft.Cpp.Default.props" />
  <PropertyGroup Label="Configuration">
    <ConfigurationType>$configType</ConfigurationType>
    <!-- Whichever compiler the installed Visual Studio ships with (v143 in VS 2022, v145 in VS 2026, ...) -->
    <PlatformToolset>`$(DefaultPlatformToolset)</PlatformToolset>
    <CharacterSet>Unicode</CharacterSet>
  </PropertyGroup>
  <PropertyGroup Condition="'`$(Configuration)'=='Debug'" Label="Configuration">
    <UseDebugLibraries>true</UseDebugLibraries>
  </PropertyGroup>
  <PropertyGroup Condition="'`$(Configuration)'=='Release'" Label="Configuration">
    <UseDebugLibraries>false</UseDebugLibraries>
    <WholeProgramOptimization>true</WholeProgramOptimization>
  </PropertyGroup>
  <Import Project="`$(VCTargetsPath)\Microsoft.Cpp.props" />
  <ImportGroup Label="ExtensionSettings" />
  <ImportGroup Label="Shared" />
  <ImportGroup Label="PropertySheets">
    <Import Project="`$(UserRootDir)\Microsoft.Cpp.`$(Platform).user.props" Condition="exists('`$(UserRootDir)\Microsoft.Cpp.`$(Platform).user.props')" Label="LocalAppDataPlatform" />
    <Import Project="..\..\SteamWand.Windows.props" />
  </ImportGroup>
  <PropertyGroup Label="UserMacros" />
  <ItemDefinitionGroup>
    <ClCompile>
      <PreprocessorDefinitions>$defines;%(PreprocessorDefinitions)</PreprocessorDefinitions>
    </ClCompile>$link
  </ItemDefinitionGroup>
  <ItemGroup>
    <ClCompile Include="$sourceFile" />
  </ItemGroup>
  <ItemGroup>
    <ClInclude Include="$headerFile" />
  </ItemGroup>
  <Import Project="`$(VCTargetsPath)\Microsoft.Cpp.targets" />
  <ImportGroup Label="ExtensionTargets" />
</Project>
"@

$filters = @"
<?xml version="1.0" encoding="utf-8"?>
<Project ToolsVersion="4.0" xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <ItemGroup>
    <Filter Include="Source Files">
      <UniqueIdentifier>{4FC737F1-C7A5-4376-A066-2A32D752A2FF}</UniqueIdentifier>
    </Filter>
    <Filter Include="Header Files">
      <UniqueIdentifier>{93995380-89BD-4B04-88EB-625FBE52EBFB}</UniqueIdentifier>
    </Filter>
    <Filter Include="Resources">
      <UniqueIdentifier>{67DA6AB6-F800-4C08-8B7A-83BB121AAD01}</UniqueIdentifier>
    </Filter>
  </ItemGroup>
  <ItemGroup>
    <ClCompile Include="$sourceFile">
      <Filter>Source Files</Filter>
    </ClCompile>
  </ItemGroup>
  <ItemGroup>
    <ClInclude Include="$headerFile">
      <Filter>Header Files</Filter>
    </ClInclude>
  </ItemGroup>
</Project>
"@

# ---- Starter source ------------------------------------------------------------------------

$header = @"
#pragma once

// $project
// Functions defined in a header must be inline (or templates), otherwise including
// this header from two .cpp files gives "already defined" linker errors (LNK2005).
"@

if ($Library) {
    $source = @"
#include "$headerFile"
"@
} else {
    $source = @"
#include "$headerFile"

#include <iostream>

int main()
{
    std::cout << "$project\n";
    return 0;
}
"@
}

# ---- Solution entries ----------------------------------------------------------------------

$cppProjectType = '{8BC9CEB8-8B4A-11D0-8D11-00A0C91BC942}'
$lines = [System.Collections.Generic.List[string]]::new()
$lines.AddRange([string[]]($sln -split "`r?`n"))
if ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -eq '') { $lines.RemoveAt($lines.Count - 1) }

$globalAt = -1
for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq 'Global') { $globalAt = $i; break } }
if ($globalAt -lt 0) { throw "Couldn't find the 'Global' section in SteamWand.sln." }

$configsEnd = -1
$inConfigs = $false
for ($i = $globalAt; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match 'GlobalSection\(ProjectConfigurationPlatforms\)') { $inConfigs = $true; continue }
    if ($inConfigs -and $lines[$i].Trim() -eq 'EndGlobalSection') { $configsEnd = $i; break }
}
if ($configsEnd -lt 0) { throw "Couldn't find the ProjectConfigurationPlatforms section in SteamWand.sln." }

$configLines = foreach ($cfg in 'Debug', 'Release') {
    "`t`t$guid.$cfg|x64.ActiveCfg = $cfg|x64"
    "`t`t$guid.$cfg|x64.Build.0 = $cfg|x64"
}
# Insert the later position first so the earlier index stays valid
$lines.InsertRange($configsEnd, [string[]]$configLines)
$lines.InsertRange($globalAt, [string[]]@(
    "Project(`"$cppProjectType`") = `"$project`", `"SteamWand\$folder\$project.vcxproj`", `"$guid`"",
    'EndProject'
))

# ---- Write everything ----------------------------------------------------------------------

New-Item -ItemType Directory -Path $dir | Out-Null
Write-CrlfFile (Join-Path $dir "$project.vcxproj") $vcxproj
Write-CrlfFile (Join-Path $dir "$project.vcxproj.filters") $filters
Write-CrlfFile (Join-Path $dir $headerFile) $header
Write-CrlfFile (Join-Path $dir $sourceFile) $source

# Keep the solution's byte-order mark if it had one
$slnBytes = [System.IO.File]::ReadAllBytes($slnPath)
$slnEncoding = if ($slnBytes.Length -ge 3 -and $slnBytes[0] -eq 0xEF -and $slnBytes[1] -eq 0xBB -and $slnBytes[2] -eq 0xBF) {
    New-Object System.Text.UTF8Encoding $true
} else { $utf8 }
[System.IO.File]::WriteAllText($slnPath, (($lines -join "`r`n") + "`r`n"), $slnEncoding)

$kind = if ($Library) { 'static library' } else { 'console app' }
Write-Host ""
Write-Host "Added $project ($kind) in SteamWand\$folder" -ForegroundColor Green
Write-Host "  - If SteamWand.sln is open, Visual Studio asks to reload it: click 'Reload All'."
Write-Host "  - Add files with right-click > Add > New Item, never by changing project properties."
if ($Library) {
    Write-Host "  - To use it from another project: right-click that project > Add > Reference... > tick $project."
}
Write-Host "  - Then: git add SteamWand.sln SteamWand\$folder"
