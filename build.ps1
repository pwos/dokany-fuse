# Clones the Dokany source into cloned/, applies patches/*.patch and builds the FUSE library into out/.
# Keep this file ASCII only: Windows PowerShell 5.1 reads UTF-8 without BOM as ANSI.
[CmdletBinding()]
param(
    # Build the unchanged upstream source (baseline for comparison). Needs a fresh cloned/ folder.
    [switch]$NoPatches
)

$ErrorActionPreference = 'Stop'

$upstreamUrl = 'https://github.com/dokan-dev/dokany.git'
$upstreamTag = 'v2.3.1.1000'
# the tag is checked against this commit, in case it is ever moved
$upstreamCommit = 'f1d5de68ff459af94e309cfdd171e4b8ca2af4dd'

$cloneDir = Join-Path $PSScriptRoot 'cloned'
$cloneTempDir = Join-Path $PSScriptRoot 'cloned.tmp'
$patchDir = Join-Path $PSScriptRoot 'patches'
$buildDir = Join-Path $PSScriptRoot 'build'
$outDir = Join-Path $PSScriptRoot 'out'
# kept inside .git, so it does not show up as a change in the clone
$stampName = '.git\dokany-fuse-stamp.txt'

function Invoke-Tool {
    param([string]$Tool, [string[]]$Arguments)
    # Git writes progress to stderr. With redirected output, Windows PowerShell 5.1 would turn that into a
    # terminating error under 'Stop'. Failures are detected by the exit code.
    $ErrorActionPreference = 'Continue'
    & $Tool @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Tool $($Arguments -join ' ') failed with exit code $LASTEXITCODE."
    }
}

function Find-CMake {
    $command = Get-Command cmake.exe -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (Test-Path $vswhere) {
        $vs = & $vswhere -latest -property installationPath
        if ($vs) {
            $bundled = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
            if (Test-Path $bundled) { return $bundled }
        }
    }
    throw 'CMake not found: neither on PATH nor in Visual Studio.'
}

# Hash of all differences between the clone and the upstream commit (patches and manual edits).
# New files count only after "git add".
function Get-SourceHash {
    param([string]$Repository)
    $diffFile = Join-Path $Repository '.git\dokany-fuse-diff.tmp'
    Invoke-Tool git @('-C', $Repository, 'diff', 'HEAD', '--binary', '--no-ext-diff', "--output=$diffFile")
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $diffFile).Hash
    Remove-Item -LiteralPath $diffFile
    return $hash
}

$patches = @()
if (-not $NoPatches -and (Test-Path $patchDir)) {
    $patches = @(Get-ChildItem -LiteralPath $patchDir -Filter '*.patch' -File | Sort-Object Name)
}

# what cloned/ should contain: the upstream commit and these patches
$expected = @("upstream $upstreamTag $upstreamCommit")
foreach ($patch in $patches) {
    $expected += "patch $($patch.Name) $((Get-FileHash -Algorithm SHA256 -LiteralPath $patch.FullName).Hash)"
}

if (-not (Test-Path $cloneDir)) {
    # Prepare in cloned.tmp and rename at the end, so an interrupted run leaves no half-ready cloned/.
    if (Test-Path $cloneTempDir) { Remove-Item -LiteralPath $cloneTempDir -Recurse -Force }
    Invoke-Tool git @('-c', 'advice.detachedHead=false', 'clone', '--config', 'core.autocrlf=false', '--depth', '1',
        '--branch', $upstreamTag, $upstreamUrl, $cloneTempDir)
    $head = Invoke-Tool git @('-C', $cloneTempDir, 'rev-parse', 'HEAD')
    if ($head -ne $upstreamCommit) {
        throw "Tag $upstreamTag points to $head, expected $upstreamCommit."
    }
    foreach ($patch in $patches) {
        Write-Host "Applying $($patch.Name)"
        # --index: files added by a patch are part of "git diff HEAD" too
        Invoke-Tool git @('-C', $cloneTempDir, 'apply', '--index', $patch.FullName)
    }
    $stamp = $expected + "source $(Get-SourceHash $cloneTempDir)"
    Set-Content -LiteralPath (Join-Path $cloneTempDir $stampName) -Value $stamp -Encoding Ascii
    Rename-Item -LiteralPath $cloneTempDir -NewName (Split-Path $cloneDir -Leaf)
}

# cloned/ may contain unsaved patch work, so this script never resets or deletes it
$stampFile = Join-Path $cloneDir $stampName
if (-not (Test-Path $stampFile)) {
    throw "$cloneDir was not prepared by this script. Save your changes, remove the folder and run again."
}
$stamp = @(Get-Content -LiteralPath $stampFile)
$prepared = @($stamp | Where-Object { $_ -notlike 'source *' })
if (($prepared -join "`n") -ne ($expected -join "`n")) {
    throw ("$cloneDir does not match the requested sources.`n" +
        "It contains:`n  $($prepared -join "`n  ")`nRequested:`n  $($expected -join "`n  ")`n" +
        'Save your changes from cloned/ (if any), remove the folder and run again.')
}
$head = Invoke-Tool git @('-C', $cloneDir, 'rev-parse', 'HEAD')
if ($head -ne $upstreamCommit) {
    throw "$cloneDir is at commit $head, expected $upstreamCommit."
}
$edited = $stamp -notcontains "source $(Get-SourceHash $cloneDir)"
if ($edited) {
    Write-Warning 'cloned/ has edits that are not in patches/. They are included in this build.'
}

$cmake = Find-CMake
Invoke-Tool $cmake @('-S', $PSScriptRoot, '-B', $buildDir, '-A', 'x64')
Invoke-Tool $cmake @('--build', $buildDir, '--config', 'Release')

# start from an empty out/, so it never mixes files of different builds
if (Test-Path $outDir) { Remove-Item -LiteralPath $outDir -Recurse -Force }
Invoke-Tool $cmake @('--install', $buildDir, '--config', 'Release', '--prefix', $outDir)

$info = @($expected)
if ($patches.Count -eq 0) { $info += 'no patches: unchanged upstream source (only the DLL name differs)' }
if ($edited) { $info += 'WARNING: built with local edits in cloned/ that are not in patches/' }
Set-Content -LiteralPath (Join-Path $outDir 'build-info.txt') -Value $info -Encoding Ascii

Write-Host ''
Write-Host "Done: $outDir"
$info | ForEach-Object { Write-Host "  $_" }
