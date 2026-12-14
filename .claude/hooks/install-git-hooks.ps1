<#
    install-git-hooks.ps1 -- puts the personal-data guard into git itself (ISSUE-001).

    RUN (from anywhere; safe to repeat):
        powershell -NoProfile -ExecutionPolicy Bypass -File friendsheet-agents/.claude/hooks/install-git-hooks.ps1
    Run it after `git init` or a fresh clone of any Friendsheet repo: .git/hooks is never versioned.

    WHAT IT DOES. For every repo from project-config.md that has a .git folder it writes two small
    hooks, pre-commit and commit-msg, which call personal-data-guard.ps1. Git runs them for every
    commit: from Claude, from a terminal and from VS Code. A missing guard blocks the commit.
    It never overwrites a hook somebody else wrote: it stops and says which one.

    The hooks find the guard by a relative path (../friendsheet-agents), so the repos must stay next to
    each other; moving the whole Friendsheet folder is fine.

    EXIT CODES: 0 = every existing repo has the hooks, 1 = something was not installed. ASCII only.
#>

[CmdletBinding()]
param(
    # Tests only. Default: .claude/rules/project-config.md of the repo this script lives in.
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'
$Marker = 'personal-data-guard'
$AgentsRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSCommandPath))

$Shim = @'
#!/bin/sh
# personal-data-guard (Friendsheet) -- installed by friendsheet-agents/.claude/hooks/install-git-hooks.ps1
# Do not edit: run the installer again instead.
top=$(git rev-parse --show-toplevel) || exit 1
guard="$top/../friendsheet-agents/.claude/hooks/personal-data-guard.ps1"
if [ ! -f "$guard" ]; then
  echo "personal-data-guard: BRAK SKRYPTU $guard -- blokuje commit" >&2
  exit 1
fi
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$guard" __ARGS__ </dev/null || exit 1
exit 0
'@

function Get-ConfigValue([string]$Text, [string]$Key) {
    $m = [regex]::Match($Text, '(?m)^\s*' + [regex]::Escape($Key) + '\s*:\s*"((?:[^"\\]|\\.)*)"')
    if (-not $m.Success) { return $null }
    return ($m.Groups[1].Value -replace '\\\\', '\')
}

$cfg = if ($ConfigPath) { $ConfigPath } else { Join-Path $AgentsRoot '.claude/rules/project-config.md' }
if (-not (Test-Path -LiteralPath $cfg -PathType Leaf)) {
    Write-Host "install-git-hooks: brak $cfg -- skopiuj project-config.example.md i uzupelnij sciezki"
    exit 1
}
$text = [System.IO.File]::ReadAllText($cfg, [System.Text.Encoding]::UTF8)
$roots = @($AgentsRoot, (Get-ConfigValue $text 'vault_local_path'), (Get-ConfigValue $text 'code_local_path'))

$failed = $false
foreach ($root in $roots) {
    if (-not $root) { Write-Host 'install-git-hooks: pusta sciezka w project-config.md'; $failed = $true; continue }
    if (-not (Test-Path -LiteralPath (Join-Path $root '.git'))) {
        Write-Host "  -     $root (nie ma jeszcze .git -- uruchom ponownie po git init)"
        continue
    }
    $dir = (& git -C $root rev-parse --git-path hooks).Trim()
    if ($LASTEXITCODE -ne 0) { throw "git rev-parse w $root" }
    if (-not [System.IO.Path]::IsPathRooted($dir)) { $dir = Join-Path $root $dir }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    foreach ($h in @(@('pre-commit', '-PreCommit "$top"'), @('commit-msg', '-CommitMsg "$1"'))) {
        $file = Join-Path $dir $h[0]
        if ((Test-Path -LiteralPath $file) -and -not [System.IO.File]::ReadAllText($file).Contains($Marker)) {
            Write-Host "  STOP  $file -- jest tu cudzy hook, nie nadpisuje"
            $failed = $true
            continue
        }
        # LF line ends: sh does not accept CRLF
        [System.IO.File]::WriteAllText($file, $Shim.Replace('__ARGS__', $h[1]).Replace("`r`n", "`n") + "`n")
        Write-Host "  ok    $file"
    }
}
if ($failed) { exit 1 }
exit 0
