[CmdletBinding()]
param(
    [Parameter(Position = 0)][ValidateSet('ARM', 'x86', 'x64')][string]$Architecture = 'x86',
    [Parameter(Position = 1)][ValidateSet('Debug', 'Release')][string]$Configuration = 'Debug',
    [Parameter(Position = 2)][string]$MSBuild = $env:MSBUILD_PATH,
    [Parameter(Position = 3)][string]$TargetSdk = $env:UAP_SDK_VERSION,
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($MSBuild)) { throw 'MSBuild path is unavailable.' }
if ([string]::IsNullOrWhiteSpace($TargetSdk)) { throw 'Target SDK is unavailable.' }

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$projectDir = Join-Path $root 'Screenlocker'
$sourceProject = Join-Path $projectDir 'Screenlocker.csproj'
$temporaryProject = Join-Path $projectDir '.Screenlocker.CI.csproj'

# Hosted Windows runners do not include every historical Windows Mobile extension SDK.
# Build a temporary project overlay against the newest installed extension SDK that is
# not newer than the selected UAP SDK. The checked-in project and package minimum stay unchanged.
$extensionRoot = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Extension SDKs\WindowsMobile'
$targetVersion = [version]$TargetSdk
$extension = Get-ChildItem -LiteralPath $extensionRoot -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path (Join-Path $_.FullName 'SDKManifest.xml') } |
    ForEach-Object {
        $parsed = $null
        if ([version]::TryParse($_.Name, [ref]$parsed)) {
            [pscustomobject]@{ Name = $_.Name; Version = $parsed }
        }
    } |
    Where-Object { $_.Version -le $targetVersion } |
    Sort-Object Version -Descending |
    Select-Object -First 1
if (!$extension) { throw "No Windows Mobile extension SDK <= $TargetSdk is installed." }

$source = Get-Content -LiteralPath $sourceProject -Raw
$pattern = 'WindowsMobile, Version=\d+\.\d+\.\d+\.\d+'
if ($source -notmatch $pattern) { throw 'WindowsMobile SDKReference was not found in the project.' }
$overlay = [regex]::Replace($source, $pattern, "WindowsMobile, Version=$($extension.Name)")
[IO.File]::WriteAllText($temporaryProject, $overlay, [Text.UTF8Encoding]::new($false))

try {
    $options = @(
        $temporaryProject, '/restore', '/t:Build', '/nologo', '/nr:false', '/v:minimal', '/m:1',
        "/p:Configuration=$Configuration",
        "/p:Platform=$Architecture",
        "/p:TargetPlatformVersion=$TargetSdk",
        '/p:AppxPackageSigningEnabled=false'
        )
        if (!$CheckOnly) {
            $options += @(
                '/p:GenerateAppxPackageOnBuild=true',
            '/p:AppxBundle=Never',
            ('/p:AppxBundlePlatforms=' + $Architecture),
            '/p:UapAppxPackageBuildMode=SideloadOnly'
        )
    }
    & $MSBuild @options
    if ($LASTEXITCODE -ne 0) { throw "Build failed for $Architecture $Configuration" }
    if (!$CheckOnly) {
        Get-ChildItem -LiteralPath (Join-Path $projectDir 'AppPackages') -Directory -Filter '.Screenlocker.CI_*' |
            ForEach-Object {
                $name = $_.Name -replace '^\.Screenlocker\.CI_', 'Screenlocker_'
                Move-Item -LiteralPath $_.FullName -Destination (Join-Path $_.Parent.FullName $name)
            }
        Get-ChildItem -LiteralPath (Join-Path $projectDir 'AppPackages') -Recurse -File -Filter '.Screenlocker.CI_*.appx' |
            ForEach-Object {
                $name = $_.Name -replace '^\.Screenlocker\.CI_', 'Screenlocker_'
                Move-Item -LiteralPath $_.FullName -Destination (Join-Path $_.DirectoryName $name)
            }
    }
    Write-Host "Screenlocker CI used Windows Mobile extension SDK $($extension.Name) with UAP SDK $TargetSdk."
} finally {
    Remove-Item -LiteralPath $temporaryProject -Force -ErrorAction SilentlyContinue
}
