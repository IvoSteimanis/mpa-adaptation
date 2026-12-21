<#
.SYNOPSIS
    Generate the R figures for the replication package.

.DESCRIPTION
    These cannot be produced from run.do in batch mode: Stata answers
    "request ignored because of batch mode" to every `shell` call and leaves
    _rc at 0, so run.do silently reported success for figures it never made
    (found 2026-09-09, after the figures on disk turned out to date from a
    manual run weeks earlier).

    Run this after run.do, from the replication package root:
        .\run_figures.ps1

    Then verify:
        python code\check_figures_distinct.py
#>

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$env:REPLICATION_ROOT = $root

$figures = @(
    'fig_field_trajectories',
    'fig_main_results',
    'fig_endgame_and_regimes',
    'fig_revision_heatmap'
)

# Resolve Rscript. PATH first; otherwise probe the standard Windows install
# locations, newest R version first. Do not hardcode a single path: this
# machine has Rscript on the Git Bash PATH but not PowerShell's, and a
# hardcoded path silently rots at the next R upgrade.
$rscriptPath = $null
$onPath = Get-Command Rscript -ErrorAction SilentlyContinue
if ($null -ne $onPath) {
    $rscriptPath = $onPath.Source
} else {
    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($base in @("$env:ProgramFiles\R", "${env:ProgramFiles(x86)}\R", "$env:LOCALAPPDATA\Programs\R")) {
        if (Test-Path $base) {
            $versionDirs = Get-ChildItem $base -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending
            foreach ($dir in $versionDirs) {
                $candidates.Add((Join-Path $dir.FullName 'bin\x64\Rscript.exe'))
                $candidates.Add((Join-Path $dir.FullName 'bin\Rscript.exe'))
            }
        }
    }
    $rscriptPath = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}

if ([string]::IsNullOrEmpty($rscriptPath)) {
    Write-Error "Rscript not found on PATH or under Program Files\R. Install R or add Rscript to PATH."
    exit 1
}
Write-Host "Using Rscript: $rscriptPath"
$rscript = [pscustomobject]@{ Source = $rscriptPath }

$logDir = Join-Path $root 'code\logs'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Force $logDir | Out-Null }

# Do NOT use `& Rscript ... *> file`. In PowerShell 5.1, redirecting a native
# command's stderr wraps every line in an ErrorRecord (NativeCommandError) and
# trips $ErrorActionPreference='Stop' even when the exe returned 0 -- and R
# writes its ordinary warnings to stderr, so every figure "failed". Start-Process
# with separate redirect files gives a truthful ExitCode.
function Quote-Arg { param([string]$s) if ($s -match '\s') { '"' + $s + '"' } else { $s } }

$failed = 0
foreach ($f in $figures) {
    Write-Host ("R figure: {0,-34} " -f $f) -NoNewline
    $outFile = Join-Path $logDir "$f.Rout"
    $errFile = Join-Path $logDir "$f.Rerr"
    $scriptPath = Join-Path $root "code\$f.R"
    $proc = Start-Process -FilePath $rscript.Source `
                          -ArgumentList (Quote-Arg $scriptPath) `
                          -WorkingDirectory $root `
                          -NoNewWindow -Wait -PassThru `
                          -RedirectStandardOutput $outFile `
                          -RedirectStandardError $errFile
    if ($proc.ExitCode -eq 0) {
        Write-Host 'OK'
    } else {
        Write-Host "FAILED rc=$($proc.ExitCode) (see code/logs/$f.Rout and .Rerr)"
        $failed++
    }
}

if ($failed -gt 0) {
    Write-Error "$failed R figure(s) failed."
    exit 1
}

Write-Host ''
Write-Host "All $($figures.Count) R figures written. Now run:"
Write-Host '    python code\check_figures_distinct.py'
