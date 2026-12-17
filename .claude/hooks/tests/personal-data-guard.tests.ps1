<#
    personal-data-guard.tests.ps1 -- tests for the personal-data guard, its git hooks and the stem
    builder (ISSUE-001).

    RUN (from the friendsheet-agents root):
        powershell -NoProfile -ExecutionPolicy Bypass -File .claude/hooks/tests/personal-data-guard.tests.ps1
    Exit code 0 = all passed, 1 = at least one failure (listed at the end).

    WHAT IT DOES
      - builds a throwaway copy of the setup in %TEMP%: three git repos (agents with copies of the
        scripts, vault, code), a personal_data_dir and a small INVENTED data copy;
      - builds the stem list from that copy with the real build-stems.ps1 and installs the real hooks;
      - runs REAL `git commit` in each repo: what must be refused does not create a commit;
      - feeds PreToolUse JSON to the guard, one powershell process per case, as the harness does;
      - checks every content refusal for a leak (the name, the word or the line in the message);
      - checks THE LIST against personal-data.gitignore and against .gitignore of the REAL repos.
    It never writes into the real repos and never reads the real list. ASCII only (PowerShell 5.1).
#>

$ErrorActionPreference = 'Stop'

$TestsDir = Split-Path -Parent $PSCommandPath
$HooksDir = Split-Path -Parent $TestsDir
$RealAgents = Split-Path -Parent (Split-Path -Parent $HooksDir)
$SettingsPath = Join-Path $RealAgents '.claude/settings.json'
$RealConfig = Join-Path $RealAgents '.claude/rules/project-config.md'
$BlockPath = Join-Path $HooksDir 'personal-data.gitignore'

# THE LIST -- the same as in personal-data-guard.ps1 and personal-data.gitignore.
$Listed = @('sample.db', 'sample.db-journal', 'sample.db-wal', 'sample.db-shm', 'sample.sqlite', 'sample.sqlite3', 'sample.sqlite-wal',
    'sample.age', 'sample.tar', 'sample.zip', 'sample.7z', 'sample.rar', 'sample.tar.gz',
    'friendsheet_export_2030-01-01.json', 'firebase-konto.json', 'firebase-konto-2.json', 'sample.html', 'sample.pdf',
    'sample.csv', 'sample.tsv', 'sample.xls', 'sample.xlsx', 'sample.ods',
    'sample.jks', 'sample.keystore', 'sample.p12', 'sample.pfx', 'sample.pem', 'key.properties', 'google-services.json',
    'serviceAccountKey.json', 'x-firebase-adminsdk-y.json') +
    (@('jpg', 'jpeg', 'png', 'heic', 'heif', 'webp', 'gif', 'bmp', 'tif', 'tiff', 'dng', 'mp4', 'mov') | ForEach-Object { "sample.$_" })
$UiImageNames = @('png', 'jpg', 'jpeg', 'gif', 'webp') | ForEach-Object { "ic_sample.$_" }
$RootFolders = @('exports', 'backups', 'personal-data', 'real-data')

$script:Failures = New-Object System.Collections.Generic.List[string]
$script:Count = 0

function Assert-True([bool]$Condition, [string]$Name, [string]$Detail = '') {
    $script:Count++
    if ($Condition) { Write-Host "  ok    $Name" }
    else {
        Write-Host "  FAIL  $Name -- $Detail"
        $script:Failures.Add("$Name -- $Detail")
    }
}

function Invoke-Process([string]$File, [string]$Arguments, [string]$StdIn = '', [hashtable]$Env = @{}) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $File
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    foreach ($k in $Env.Keys) { $psi.EnvironmentVariables[$k] = $Env[$k] }
    $proc = [System.Diagnostics.Process]::Start($psi)
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($StdIn)
    $proc.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
    $proc.StandardInput.Close()
    $errTask = $proc.StandardError.ReadToEndAsync()
    $out = $proc.StandardOutput.ReadToEnd()
    $proc.WaitForExit()
    return [pscustomobject]@{ Code = $proc.ExitCode; Err = $errTask.Result; Out = $out }
}

function Invoke-Script([string]$Path, [string]$Arguments = '', [string]$StdIn = '') {
    return Invoke-Process 'powershell' ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $Path + '" ' + $Arguments) $StdIn
}

function Invoke-Git([string]$Repo, [string]$Arguments, [switch]$MayFail) {
    $r = Invoke-Process 'git' ('-C "' + $Repo + '" -c user.name=t -c user.email=t@example.invalid -c core.autocrlf=false ' + $Arguments)
    if ($r.Code -ne 0 -and -not $MayFail) { throw "git $Arguments in $Repo failed: $($r.Err)" }
    return $r
}

function Get-CommitCount([string]$Repo) {
    $r = Invoke-Git $Repo 'rev-list --count --all' -MayFail
    return [int]($r.Out.Trim())
}

function Test-Ignored([string]$Repo, [string]$Rel) {
    $r = Invoke-Process 'git' ('-C "' + $Repo + '" check-ignore -q --no-index "' + $Rel + '"')
    if ($r.Code -gt 1) { throw "git check-ignore failed in ${Repo}: $($r.Err)" }
    return $r.Code -eq 0
}

function Get-ConfigValue([string]$Text, [string]$Key) {
    $m = [regex]::Match($Text, '(?m)^\s*' + [regex]::Escape($Key) + '\s*:\s*"((?:[^"\\]|\\.)*)"')
    if (-not $m.Success) { return $null }
    return ($m.Groups[1].Value -replace '\\\\', '\')
}

function New-Payload([string]$Path, [string]$Tool = 'Write', [string]$Cwd = $null, [string]$Key = 'file_path') {
    if (-not $Cwd) { $Cwd = $TmpAgents }
    $ti = @{ content = '' }
    $ti[$Key] = $Path
    return @{ hook_event_name = 'PreToolUse'; tool_name = $Tool; tool_input = $ti; cwd = $Cwd }
}

function New-ShellPayload([string]$Command, [string]$Tool = 'Bash') {
    return @{ hook_event_name = 'PreToolUse'; tool_name = $Tool; tool_input = @{ command = $Command }; cwd = $TmpAgents }
}

function Invoke-Guard($Payload) { return Invoke-Script $Guard '' ($Payload | ConvertTo-Json -Depth 5 -Compress) }

function Assert-Guard([string]$Name, $Result, [int]$Code, [string]$ErrLike = '') {
    $ok = $Result.Code -eq $Code
    if ($ok -and $ErrLike) { $ok = $Result.Err.Contains($ErrLike) }
    Assert-True $ok $Name "exit=$($Result.Code), want=$Code; stderr: $((($Result.Err -split "`n") | Select-Object -First 3) -join ' | ')"
}

# Assert-Guard + the refusal names neither a person nor the line.
function Assert-Content([string]$Name, $Result, [int]$Code, [string]$ErrLike = '') {
    Assert-Guard $Name $Result $Code $ErrLike
    $text = $Result.Err + $Result.Out
    Assert-True ($text -notmatch $LeakPattern) "$Name -- no name and no line in the message" ((($text -split "`n") | Select-Object -First 3) -join ' | ')
}

function Write-TestConfig([string]$Vault, [string]$Code, [switch]$NoDataDir) {
    $lines = @('# throwaway config for personal-data-guard.tests.ps1',
        ('vault_local_path: "' + ($Vault -replace '\\', '\\') + '"'),
        ('code_local_path: "' + ($Code -replace '\\', '\\') + '"'))
    if (-not $NoDataDir) { $lines += ('personal_data_dir: "' + ($DataDir -replace '\\', '\\') + '"') }
    [System.IO.File]::WriteAllText($Config, ($lines -join "`n"))
}

function Write-TextFile([string]$Path, [string]$Text) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
    [System.IO.File]::WriteAllText($Path, $Text)
}

# A PNG as far as the guard reads it (ISSUE-034): signature, IHDR with width and height, then a few more
# bytes (bit depth, colour type, a dummy CRC and padding). -NoSignature: the same bytes without the first 8.
function Write-PngFile([string]$Path, [int]$Width, [int]$Height, [switch]$NoSignature) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
    $be = { param([int]$v) @([byte](($v -shr 24) -band 255), [byte](($v -shr 16) -band 255), [byte](($v -shr 8) -band 255), [byte]($v -band 255)) }
    $bytes = @()
    if (-not $NoSignature) { $bytes += [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A) }
    $bytes += [byte[]](0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52) + (& $be $Width) + (& $be $Height) + [byte[]](8, 6, 0, 0, 0) + [byte[]](0, 0, 0, 0) + [byte[]](0) * 32
    [System.IO.File]::WriteAllBytes($Path, [byte[]]$bytes)
}

# Stages a file and tries a REAL commit. Returns git's result and whether a commit appeared.
function Invoke-TrialCommit([string]$Repo, [string]$Rel, [string]$Message = 'proba') {
    $before = Get-CommitCount $Repo
    $null = Invoke-Git $Repo ('add -f -- "' + $Rel + '"')
    $r = Invoke-Git $Repo ('commit -m "' + $Message + '"') -MayFail
    $made = (Get-CommitCount $Repo) -gt $before
    if (-not $made) {
        $null = Invoke-Git $Repo ('rm -q -f --cached -- "' + $Rel + '"')
        Remove-Item -LiteralPath (Join-Path $Repo $Rel) -Force
    }
    return [pscustomobject]@{ Code = $r.Code; Err = $r.Err; Out = $r.Out; Made = $made }
}

function Assert-CommitRefused([string]$Name, $Trial, [string]$ErrLike) {
    Assert-True (-not $Trial.Made -and $Trial.Err.Contains($ErrLike)) $Name "made=$($Trial.Made); stderr: $((($Trial.Err -split "`n") | Select-Object -First 3) -join ' | ')"
    Assert-True (($Trial.Err + $Trial.Out) -notmatch $LeakPattern) "$Name -- no name and no line in the message" 'leak'
}

# --- invented people. Polish letters as code points (this file stays ASCII). ---------------------
$S = [char]0x015B   # s-acute
$L = [char]0x0142   # l-stroke
$A = [char]0x0105   # a-ogonek
$Surname = "Zmy${S}lonowska"
$People = @(
    @{ firstName = 'Testyna'; lastName = $Surname; nicknames = @("Wymy${S}linka", 'Zmys') },
    @{ firstName = "Przyk${L}adek"; lastName = 'Wymyslak'; nicknames = @() },
    @{ firstName = 'Probus'; lastName = 'Zmy'; nicknames = @('Zmyslak') },
    @{ firstName = 'Testomir'; lastName = ''; nicknames = @() }
)
$InventedMeetings = @(
    @{ name = "Wymy${S}lone ogniska nad jeziorem testowym"; notes = @("Zmy${S}lona notatka o zielonym krokodylu") },
    @{ name = 'Kino'; notes = @('fajnie') }
)
# a name, a nickname, a phrase or the marker in a message = the guard leaked what it must not
$LeakPattern = '(?i)zmy\S{0,2}lon|wymy\S{0,2}lin|wymyslak|testyn|krokodyl|liniatajna'

$TmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('friendsheet-guard-tests-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$TmpAgents = Join-Path $TmpRoot 'friendsheet-agents'
$TmpVault = Join-Path $TmpRoot 'friendsheet-vault'
$TmpCode = Join-Path $TmpRoot 'friendsheet-code'
$Outside = Join-Path $TmpRoot 'outside'
$DataDir = Join-Path $TmpRoot 'data'
$Guard = Join-Path $TmpAgents '.claude/hooks/personal-data-guard.ps1'
$Installer = Join-Path $TmpAgents '.claude/hooks/install-git-hooks.ps1'
$Builder = Join-Path $TmpAgents '.claude/hooks/build-stems.ps1'
$Config = Join-Path $TmpAgents '.claude/rules/project-config.md'
$StemsFile = Join-Path $DataDir 'rdzenie-blokady.txt'

try {
    foreach ($d in @($TmpAgents, $TmpVault, $Outside, (Join-Path $DataDir '2030-01-01'), (Join-Path $TmpAgents '.claude/hooks'), (Join-Path $TmpAgents '.claude/rules'))) {
        New-Item -ItemType Directory -Force -Path $d | Out-Null
    }
    foreach ($f in @('personal-data-guard.ps1', 'install-git-hooks.ps1', 'build-stems.ps1')) {
        Copy-Item -LiteralPath (Join-Path $HooksDir $f) -Destination (Join-Path $TmpAgents ".claude/hooks/$f")
    }
    foreach ($d in @($TmpAgents, $TmpVault)) { $null = Invoke-Git $d 'init -q' }
    Write-TextFile (Join-Path $TmpAgents '.gitignore') ".claude/`n"
    Write-TestConfig $TmpVault $TmpCode

    foreach ($f in @('personal-data-guard.ps1', 'command-guard.ps1', 'install-git-hooks.ps1', 'build-stems.ps1', 'tests/personal-data-guard.tests.ps1', 'tests/command-guard.tests.ps1')) {
        $odd = [regex]::Match([System.IO.File]::ReadAllText((Join-Path $HooksDir $f), [System.Text.Encoding]::UTF8), '[^\x00-\x7F]')
        Assert-True (-not $odd.Success) "$f is plain ASCII (PowerShell 5.1 reads it as ANSI)" "character at $($odd.Index)"
    }

    Write-Host "`n[build-stems] the list comes from the data copy, outside the repos, and prints no name"
    $copy = @{ user = @{ collections = @{
                persons  = @($People | ForEach-Object { @{ data = $_; collections = @{} } })
                meetings = @($InventedMeetings | ForEach-Object { @{ data = $_ } })
            } } } | ConvertTo-Json -Depth 8
    [System.IO.File]::WriteAllText((Join-Path $DataDir '2030-01-01/firebase-konto.json'), $copy)
    $r = Invoke-Script $Builder
    Assert-True ($r.Code -eq 0 -and $r.Out -match 'osob 4, spotkan 2') 'builds from the newest copy' "$($r.Out) $($r.Err)"
    Assert-True (($r.Out + $r.Err) -notmatch $LeakPattern) 'prints counts only' $r.Out
    $stems = [System.IO.File]::ReadAllLines($StemsFile)
    foreach ($want in @('tes zmyslonowsk', 'zmyslonowsk tes', 'pro zmy=', 'zmy= pro', 'zmyslonowsk', 'wymyslak', '=zmys', 'wymyslink', 'zmyslak', '=wymyslone ogniska nad jeziorem testowym', '=zmyslona notatka o zielonym krokodylu')) {
        Assert-True ($stems -ccontains $want) "list has: $want" ($stems -join ' / ')
    }
    foreach ($no in @('=kino', '=fajnie', 'testyn', 'zmy', '=zmy')) { Assert-True ($stems -cnotcontains $no) "list does not have: $no" }
    Write-TextFile (Join-Path $DataDir 'rdzenie-wyjatki.txt') "# zwykle slowo`n=zmys`n"
    $r = Invoke-Script $Builder
    Assert-True ($r.Out -match 'wyjatkami: 1' -and [System.IO.File]::ReadAllLines($StemsFile) -cnotcontains '=zmys') 'an exception leaves the list' $r.Out

    Write-Host "`n[lock] a repo without git hooks gets no commit; friendsheet-code may not exist yet"
    Assert-Guard 'git add before the hooks are installed: refused' (Invoke-Guard (New-ShellPayload 'git add a.md')) 2 'nie ma blokady gita'
    $r = Invoke-Script $Installer
    Assert-True ($r.Code -eq 0 -and $r.Out -match 'nie ma jeszcze .git') 'installer: two repos, code skipped' $r.Out
    Assert-Guard 'git add after the installer: passes without friendsheet-code' (Invoke-Guard (New-ShellPayload 'git add a.md')) 0
    New-Item -ItemType Directory -Force -Path $TmpCode | Out-Null
    Assert-Guard 'friendsheet-code without .git: passes' (Invoke-Guard (New-ShellPayload 'git add a.md')) 0
    $null = Invoke-Git $TmpCode 'init -q'
    Assert-Guard 'friendsheet-code after git init, before the installer: refused' (Invoke-Guard (New-ShellPayload 'git add a.md')) 2 'repo friendsheet-code nie ma blokady gita'
    Write-TextFile (Join-Path $TmpCode '.git/hooks/pre-commit') "#!/bin/sh`necho cudzy`n"
    $r = Invoke-Script $Installer
    Assert-True ($r.Code -eq 1 -and $r.Out -match 'cudzy hook') 'installer does not overwrite a foreign hook' $r.Out
    Remove-Item -LiteralPath (Join-Path $TmpCode '.git/hooks/pre-commit')
    $r = Invoke-Script $Installer
    Assert-True ($r.Code -eq 0) 'installer: all three repos' $r.Out
    $r = Invoke-Script $Installer
    Assert-True ($r.Code -eq 0) 'installer can run again' $r.Out

    Write-Host "`n[AC] REAL git commit in each of the three repos"
    foreach ($repo in @($TmpAgents, $TmpVault, $TmpCode)) {
        $n = Split-Path -Leaf $repo
        Write-TextFile (Join-Path $repo 'README.md') "Zwykly tekst.`n"
        $t = Invoke-TrialCommit $repo 'README.md'
        Assert-True $t.Made "${n}: a clean file is committed" $t.Err
        Write-TextFile (Join-Path $repo 'firebase-konto.json') '{}'
        Assert-CommitRefused "${n}: a data copy (JSON)" (Invoke-TrialCommit $repo 'firebase-konto.json') 'kopia danych w JSON'
        Write-TextFile (Join-Path $repo 'kopia.age') 'x'
        Assert-CommitRefused "${n}: a backup file" (Invoke-TrialCommit $repo 'kopia.age') 'kopia albo archiwum'
        Write-TextFile (Join-Path $repo 'dane.sqlite') 'x'
        Assert-CommitRefused "${n}: a database" (Invoke-TrialCommit $repo 'dane.sqlite') 'baza danych'
        Write-TextFile (Join-Path $repo 'docs/zdjecie.jpg') 'x'
        Assert-CommitRefused "${n}: a photo" (Invoke-TrialCommit $repo 'docs/zdjecie.jpg') 'zdjecie albo film'
        Write-TextFile (Join-Path $repo 'docs/opis.md') "linia 1`nSpotkanie: Testyna $Surname LINIATAJNA`n"
        Assert-CommitRefused "${n}: a name and surname in text" (Invoke-TrialCommit $repo 'docs/opis.md') "$n/docs/opis.md:2 (linia"
    }
    Write-TextFile (Join-Path $TmpVault 'b.md') "tekst`n"
    $t = Invoke-TrialCommit $TmpVault 'b.md' "Opis: Testyna Zmyslonowska"
    Assert-CommitRefused 'a name in the commit message (commit-msg hook)' $t 'opis commita'
    Write-TextFile (Join-Path $TmpCode 'android/app/src/main/res/mipmap-hdpi/ic_launcher.png') "x`0y"
    Assert-True (Invoke-TrialCommit $TmpCode 'android/app/src/main/res/mipmap-hdpi/ic_launcher.png').Made 'an app icon is committed'
    Write-TextFile (Join-Path $TmpCode 'assets/foto.png') "x`0y"
    Assert-CommitRefused 'an image outside app resources' (Invoke-TrialCommit $TmpCode 'assets/foto.png') 'zdjecie albo film'
    Move-Item -LiteralPath $Guard -Destination "$Guard.off"
    Write-TextFile (Join-Path $TmpVault 'c.md') "tekst`n"
    Assert-CommitRefused 'guard script missing: commit blocked' (Invoke-TrialCommit $TmpVault 'c.md') 'BRAK SKRYPTU'
    Move-Item -LiteralPath "$Guard.off" -Destination $Guard
    Move-Item -LiteralPath $StemsFile -Destination "$StemsFile.off"
    Write-TextFile (Join-Path $TmpVault 'c.md') "tekst`n"
    Assert-CommitRefused 'list missing: commit blocked' (Invoke-TrialCommit $TmpVault 'c.md') 'brak listy rdzeni'
    Move-Item -LiteralPath "$StemsFile.off" -Destination $StemsFile

    Write-Host "`n[content] every shape of a name"
    $cases = @(
        @('declined, Polish letters', "dla Testyny Zmy${S}lonowskiej"),
        @('surname first', 'Zmyslonowska Testyna'),
        @('upper case, no Polish letters', 'TESTYNA ZMYSLONOWSKA'),
        @('surname alone', "u Zmy${S}lonowskich"),
        @('camelCase', 'final testynaZmyslonowska = 1;'),
        @('camelCase after another word', 'final osobaZmyslonowska = 1;'),
        @('snake_case', 'testyna_zmyslonowska'),
        @('e-mail', 'testyna.zmyslonowska@example.invalid'),
        @('short surname in a pair', 'Probus Zmy'),
        @('short surname first', 'Zmy Probusa'),
        @('nickname from its beginning', "z Wymy${S}link${A}"),
        @('nickname + surname', 'Zmyslak Zmy'),
        @('JSON, one line', '{"firstName": "Probus", "lastName": "Zmy"}'),
        @('JSON, two lines', "{`n    `"firstName`": `"Probus`",`n    `"lastName`": `"Zmy`"`n}"),
        @('JSON with escaped letters', ('{"lastName": "Zmy' + '\' + 'u015blonowska"}')),
        @('a quoted note', "opis: `"zmy${S}lona notatka, o zielonym krokodylu`"")
    )
    foreach ($c in $cases) {
        Write-TextFile (Join-Path $TmpVault 'probka.md') ("ok`n" + $c[1] + " LINIATAJNA`n")
        Assert-Content "untracked: $($c[0])" (Invoke-Guard (New-ShellPayload 'git add probka.md')) 2 'friendsheet-vault/probka.md:'
        Assert-CommitRefused "commit: $($c[0])" (Invoke-TrialCommit $TmpVault 'probka.md') 'friendsheet-vault/probka.md:'
    }
    Write-TextFile (Join-Path $TmpVault 'doc.md') "a`nb`nc`nd`ne`n"
    Assert-True (Invoke-TrialCommit $TmpVault 'doc.md').Made 'a base file is committed'
    Write-TextFile (Join-Path $TmpVault 'doc.md') "a`nb`nc`nd`nProbus`nZmy LINIATAJNA`n"
    Assert-Content 'changed lines: the right line number, a name over two lines' (Invoke-Guard (New-ShellPayload 'git add doc.md')) 2 'friendsheet-vault/doc.md:5 (linia'
    Write-TextFile (Join-Path $TmpVault 'doc.md') "Probus`na`nb`nc`nd`nZmy`ne`n"
    Assert-Guard 'two separate places in one file are not one name' (Invoke-Guard (New-ShellPayload 'git add doc.md')) 0
    $null = Invoke-Git $TmpVault 'checkout -q -- doc.md'
    foreach ($ok in @('Testyna przyszla na kolacje', 'przezmyslonowski i niewymyslak', 'Kino, fajnie', 'zmysl i zmysly', 'zmyslona notatka', 'proba zmyslu', 'zmysly i proby')) {
        Write-TextFile (Join-Path $TmpVault 'ok.md') "$ok`n"
        Assert-Guard "passes: $ok" (Invoke-Guard (New-ShellPayload 'git add ok.md')) 0
    }
    Remove-Item -LiteralPath (Join-Path $TmpVault 'ok.md')
    Write-TextFile (Join-Path $TmpVault 'zmyslonowska-plan.md') "nic`n"
    Assert-Content 'a name in a file name: masked' (Invoke-Guard (New-ShellPayload 'git add x.md')) 2 'nazwa pliku friendsheet-vault/***-plan.md'
    Remove-Item -LiteralPath (Join-Path $TmpVault 'zmyslonowska-plan.md')

    Write-Host "`n[content] keys and files that cannot be read"
    Write-TextFile (Join-Path $TmpCode 'lib/k.dart') ('// -----BEGIN PRIV' + "ATE KEY-----`n")
    Assert-CommitRefused 'a private key in text' (Invoke-TrialCommit $TmpCode 'lib/k.dart') 'klucz prywatny'
    Write-TextFile (Join-Path $TmpCode 'lib/k.dart') ('const k = "AIz' + 'a' + ('B' * 35) + "`";`n")
    Assert-CommitRefused 'a Google API key' (Invoke-TrialCommit $TmpCode 'lib/k.dart') 'klucz API'
    $utf16 = Join-Path $TmpVault 'utf16.md'
    [System.IO.File]::WriteAllText($utf16, "Testyna Zmyslonowska", [System.Text.Encoding]::Unicode)
    Assert-Content 'UTF-16 text: refused, not skipped' (Invoke-Guard (New-ShellPayload 'git add utf16.md')) 2 'UTF-16'
    Assert-CommitRefused 'UTF-16 text: commit refused' (Invoke-TrialCommit $TmpVault 'utf16.md') 'UTF-16'
    Write-TextFile (Join-Path $TmpCode 'android/gradle/wrapper/gradle-wrapper.jar') "x`0y"
    Assert-True (Invoke-TrialCommit $TmpCode 'android/gradle/wrapper/gradle-wrapper.jar').Made 'gradle-wrapper.jar is committed'

    Write-Host "`n[command] the commit message before git runs"
    Assert-Content 'git commit -m' (Invoke-Guard (New-ShellPayload "git commit -m 'Testyna Zmyslonowska LINIATAJNA'")) 2 'tekst komendy'
    Assert-Content 'git commit -F - with a heredoc' (Invoke-Guard (New-ShellPayload "git commit -q -F - <<'EOF'`nopis Wymyslak LINIATAJNA`nEOF")) 2 'tekst komendy'
    $msg = Join-Path $Outside 'msg.txt'
    Write-TextFile $msg "Opis`nZmyslonowska LINIATAJNA`n"
    Assert-Content 'git commit -F <file>' (Invoke-Guard (New-ShellPayload "git commit -F `"$msg`"")) 2 'plik opisu commita'
    Assert-Guard 'git commit -F <missing file>: refused' (Invoke-Guard (New-ShellPayload 'git commit -F brak.txt')) 2 'nie znalazlem pliku opisu'

    Write-Host "`n[files] THE LIST, before git runs"
    foreach ($n in $Listed) { Assert-Guard "Write vault/x/$n" (Invoke-Guard (New-Payload (Join-Path $TmpVault "x\$n"))) 2 'ODMOWA zapisu' }
    foreach ($f in $RootFolders) { Assert-Guard "Write code/$f/a.txt" (Invoke-Guard (New-Payload (Join-Path $TmpCode "$f\a.txt"))) 2 'katalog prawdziwych danych' }
    foreach ($n in $UiImageNames) { Assert-Guard "Write code res/$n passes" (Invoke-Guard (New-Payload (Join-Path $TmpCode "android\app\src\main\res\mipmap-hdpi\$n"))) 0 }
    Assert-Guard 'Write vault android/.../x.png (exception only in code)' (Invoke-Guard (New-Payload (Join-Path $TmpVault 'android\app\src\main\res\x.png'))) 2 'zdjecie'
    Assert-Guard 'Write code res/raw/x.db (no exception for databases)' (Invoke-Guard (New-Payload (Join-Path $TmpCode 'android\app\src\main\res\raw\x.db'))) 2 'baza danych'
    foreach ($ok in @('lib\x.dart', 'lib\backups\b.dart', 'test\fixtures\kopia_wymyslona.json', 'drift_schemas\v1.json')) {
        Assert-Guard "Write code/$ok passes" (Invoke-Guard (New-Payload (Join-Path $TmpCode $ok))) 0
    }
    Assert-Guard 'the same file outside the repos passes' (Invoke-Guard (New-Payload (Join-Path $Outside 'x.db'))) 0
    $gitBash = '/' + $TmpCode.Substring(0, 1).ToLower() + ($TmpCode.Substring(2) -replace '\\', '/') + '/x.sqlite-wal'
    Assert-Guard 'Git Bash path' (Invoke-Guard (New-Payload $gitBash)) 2 'baza danych'
    Assert-Guard 'relative path against cwd' (Invoke-Guard (New-Payload 'test.db' -Cwd $TmpCode)) 2 'baza danych'
    Assert-Guard '..\ out of the repo' (Invoke-Guard (New-Payload (Join-Path $TmpCode '..\outside\x.db'))) 0
    foreach ($tool in @('Edit', 'MultiEdit')) { Assert-Guard $tool (Invoke-Guard (New-Payload (Join-Path $TmpCode 'x.db') -Tool $tool)) 2 'baza danych' }
    Assert-Guard 'NotebookEdit' (Invoke-Guard (New-Payload (Join-Path $TmpVault 'x.pdf') -Tool 'NotebookEdit' -Key 'notebook_path')) 2 'eksport'
    Assert-Guard 'Read passes' (Invoke-Guard (New-Payload (Join-Path $TmpCode 'x.db') -Tool 'Read')) 0

    Write-Host "`n[ISSUE-034] README screenshots: only a PNG of 540 x 1200, named a-z 0-9 -, in friendsheet-code/docs/screenshots/"
    $shots = Join-Path $TmpCode 'docs\screenshots'
    # a real commit: the pre-commit hook reads the index
    Write-PngFile (Join-Path $shots '01-lista.png') 540 1200
    $t = Invoke-TrialCommit $TmpCode 'docs/screenshots/01-lista.png'
    Assert-True $t.Made 'commit: a PNG 540 x 1200 in docs/screenshots/ is committed' $t.Err
    foreach ($case in @(
            @('docs/screenshots/duzy.png', 1080, 2400, 'a full-size phone screenshot (1080 x 2400)'),
            @('docs/screenshots/zdjecie.png', 4000, 3000, 'a photo saved as PNG'),
            @('docs/screenshots/obrocony.png', 1200, 540, 'width and height swapped'),
            @('docs/screenshots/zrzut.jpg', 540, 1200, 'the right size, but .jpg'),
            @('docs/screenshots/Zrzut-1.png', 540, 1200, 'a capital letter in the name'),
            @('docs/screenshots/zrzut 1.png', 540, 1200, 'a space in the name'),
            @('docs/screenshots/a/x.png', 540, 1200, 'a subfolder'),
            @('docs/x.png', 540, 1200, 'outside docs/screenshots/'))) {
        Write-PngFile (Join-Path $TmpCode $case[0]) $case[1] $case[2]
        Assert-CommitRefused "commit refused: $($case[3])" (Invoke-TrialCommit $TmpCode $case[0]) 'zdjecie albo film'
    }
    Write-PngFile (Join-Path $shots 'bez-sygnatury.png') 540 1200 -NoSignature
    Assert-CommitRefused 'commit refused: .png without the PNG signature' (Invoke-TrialCommit $TmpCode 'docs/screenshots/bez-sygnatury.png') 'zrzut do README'
    Write-TextFile (Join-Path $shots 'pusty.png') ''
    Assert-CommitRefused 'commit refused: an empty .png' (Invoke-TrialCommit $TmpCode 'docs/screenshots/pusty.png') 'zrzut do README'
    foreach ($repo in @($TmpVault, $TmpAgents)) {
        Write-PngFile (Join-Path $repo 'docs\screenshots\01-lista.png') 540 1200
        Assert-CommitRefused "commit refused: the same PNG in $(Split-Path -Leaf $repo) (exception only in code)" (Invoke-TrialCommit $repo 'docs/screenshots/01-lista.png') 'zdjecie albo film'
    }

    # the index decides at a commit, not the disk: a photo staged, then swapped on the disk for a good file
    Write-PngFile (Join-Path $shots 'podmiana.png') 1080 2400
    $null = Invoke-Git $TmpCode 'add -f -- docs/screenshots/podmiana.png'
    Write-PngFile (Join-Path $shots 'podmiana.png') 540 1200
    $before = Get-CommitCount $TmpCode
    $r = Invoke-Git $TmpCode 'commit -m "proba"' -MayFail
    Assert-True ((Get-CommitCount $TmpCode) -eq $before -and $r.Err.Contains('podmiana.png')) 'commit refused: 1080 x 2400 in the index, 540 x 1200 on the disk' $r.Err
    # ... and `git add` (the Claude hook) reads both: a good index with a bad disk is refused too
    Assert-Guard 'git add hook: bad index, good disk -> refused' (Invoke-Guard (New-ShellPayload 'git add docs')) 2 'podmiana.png'
    $null = Invoke-Git $TmpCode 'add -f -- docs/screenshots/podmiana.png'
    Write-PngFile (Join-Path $shots 'podmiana.png') 1080 2400
    Assert-Guard 'git add hook: good index, bad disk -> refused' (Invoke-Guard (New-ShellPayload 'git add docs')) 2 'podmiana.png'
    Write-PngFile (Join-Path $shots 'podmiana.png') 540 1200
    Assert-Guard 'git add hook: good index, good disk -> passes' (Invoke-Guard (New-ShellPayload 'git add docs')) 0
    $null = Invoke-Git $TmpCode 'rm -q -f --cached -- docs/screenshots/podmiana.png'
    Remove-Item -LiteralPath (Join-Path $shots 'podmiana.png')

    # the Claude hook at `git add` gives the same answer as pre-commit, before git runs
    Write-PngFile (Join-Path $shots '02-nowe.png') 540 1200
    Assert-Guard 'git add hook: an untracked PNG 540 x 1200 passes' (Invoke-Guard (New-ShellPayload 'git add docs/screenshots')) 0
    Write-PngFile (Join-Path $shots '02-nowe.png') 1080 2400
    Assert-Guard 'git add hook: an untracked PNG 1080 x 2400 is refused, with the rule' (Invoke-Guard (New-ShellPayload 'git add docs/screenshots')) 2 'tylko PNG 540 x 1200'
    Remove-Item -LiteralPath (Join-Path $shots '02-nowe.png')
    # Write: nothing on the disk to read yet, so no pass; other types keep their own refusal
    Assert-Guard 'Write code docs/screenshots/x.png: refused' (Invoke-Guard (New-Payload (Join-Path $shots 'x.png'))) 2 'zdjecie albo film'
    Assert-Guard 'Write code docs/screenshots/x.db: a database' (Invoke-Guard (New-Payload (Join-Path $shots 'x.db'))) 2 'baza danych'
    # a committed screenshot is a known binary: -ScanTracked finds nothing
    $r = Invoke-Script $Guard '-ScanTracked'
    Assert-True ($r.Code -eq 0 -and $r.Out -match 'trafien: 0') '-ScanTracked: a tracked screenshot is no hit' $r.Out

    Write-Host "`n[shell] only git add / git commit are looked at; -f is refused"
    foreach ($c in @('ls -la', 'git status --short', 'git commit-tree abc', 'git add --dry-run a.md')) { Assert-Guard "passes: $c" (Invoke-Guard (New-ShellPayload $c)) 0 }
    foreach ($c in @('git add -f x.md', 'cd x && git add --force x.md', "git -C `"$TmpCode`" add -f x")) { Assert-Guard "refused: $c" (Invoke-Guard (New-ShellPayload $c)) 2 'git add -f/--force' }
    Assert-Guard 'refused: PowerShell git add -fA' (Invoke-Guard (New-ShellPayload 'git add -fA .' -Tool 'PowerShell')) 2 'git add -f/--force'
    Write-TextFile (Join-Path $TmpCode 'proba.csv') 'x'
    foreach ($c in @('git add .', 'cd x && git commit -am "m"', 'git add docs/notes.md')) { Assert-Guard "a listed file waiting in another repo: $c" (Invoke-Guard (New-ShellPayload $c)) 2 'friendsheet-code/proba.csv' }
    Remove-Item -LiteralPath (Join-Path $TmpCode 'proba.csv')

    Write-Host "`n[fail-closed]"
    Assert-Guard 'Edit without file_path' (Invoke-Guard @{ tool_name = 'Edit'; tool_input = @{}; cwd = $TmpAgents }) 2 'blad straznika'
    Assert-Guard 'not JSON on stdin' (Invoke-Script $Guard '' 'not json') 2 'blad straznika'
    Assert-Guard 'empty stdin' (Invoke-Script $Guard) 2 'puste wejscie'
    Move-Item -LiteralPath $Config -Destination "$Config.off"
    Assert-Guard 'no config: write refused' (Invoke-Guard (New-Payload (Join-Path $Outside 'x.txt'))) 2 'nie znam sciezek repo'
    Assert-Guard 'no config: git add refused' (Invoke-Guard (New-ShellPayload 'git add x.md')) 2 'nie znam sciezek repo'
    Assert-Guard 'no config: other shell commands pass' (Invoke-Guard (New-ShellPayload 'ls -la')) 0
    Move-Item -LiteralPath "$Config.off" -Destination $Config
    Write-TestConfig (Join-Path $TmpRoot 'friendsheet-valut') $TmpCode
    Assert-Guard 'a typo in the folder name: refused' (Invoke-Guard (New-ShellPayload 'git add x.md')) 2 'nie wskazuje folderu friendsheet-vault'
    Write-TestConfig $TmpVault (Join-Path $TmpRoot 'nie-ma\friendsheet-code')
    Assert-Guard 'a parent folder that does not exist: refused' (Invoke-Guard (New-ShellPayload 'git add x.md')) 2 'ktorego nie ma'
    Write-TestConfig $TmpVault $TmpCode -NoDataDir
    Assert-Guard 'no personal_data_dir: refused' (Invoke-Guard (New-ShellPayload 'git add x.md')) 2 'brak wartosci personal_data_dir'
    Write-TestConfig $TmpVault $TmpCode
    $goodList = [System.IO.File]::ReadAllText($StemsFile)
    foreach ($bad in @(@("# tylko komentarz`n", 'nie ma zadnego rdzenia'), @("zmyslonowsk`nab`n", 'linia 2 listy ma mniej niz 3'))) {
        [System.IO.File]::WriteAllText($StemsFile, $bad[0])
        Assert-Guard "unusable list: $($bad[1])" (Invoke-Guard (New-ShellPayload 'git add x.md')) 2 $bad[1]
    }
    Write-TextFile (Join-Path $TmpVault 'enc.md') "Zmy${S}lonowska LINIATAJNA`n"
    foreach ($enc in @(@('Windows-1250', [System.Text.Encoding]::GetEncoding(1250)), @('UTF-16 with BOM', [System.Text.Encoding]::Unicode))) {
        [System.IO.File]::WriteAllText($StemsFile, "Zmy${S}lonowsk`r`n", $enc[1])
        Assert-Content "list in $($enc[0])" (Invoke-Guard (New-ShellPayload 'git add enc.md')) 2 'enc.md:1 (linia 1 listy)'
    }
    Remove-Item -LiteralPath (Join-Path $TmpVault 'enc.md')
    [System.IO.File]::WriteAllText($StemsFile, $goodList)

    Write-Host "`n[-ScanTracked]"
    $r = Invoke-Script $Guard '-ScanTracked'
    Assert-True ($r.Code -eq 0 -and $r.Out -match 'w 3 repo' -and $r.Out -match 'trafien: 0') 'clean repos: exit 0' $r.Out
    $null = Invoke-Git $TmpCode 'config core.hooksPath nowhere'
    Write-TextFile (Join-Path $TmpCode 'lib/y.dart') "// a`n// Zmyslonowska LINIATAJNA`n"
    $null = Invoke-Git $TmpCode 'add lib/y.dart'
    $null = Invoke-Git $TmpCode 'commit -q -m y'
    $null = Invoke-Git $TmpCode 'config --unset core.hooksPath'
    $r = Invoke-Script $Guard '-ScanTracked'
    Assert-True ($r.Code -eq 1 -and $r.Out.Contains('friendsheet-code/lib/y.dart:2 (linia') -and $r.Out -notmatch $LeakPattern) 'a name already in a repo: exit 1, place only' $r.Out

    Write-Host "`n[settings.json] the wrapper: script missing or broken -> exit 2"
    $settingsText = [System.IO.File]::ReadAllText($SettingsPath, [System.Text.Encoding]::UTF8)
    Assert-True ($settingsText -notmatch '[A-Za-z]:[\\/]') 'settings.json has no absolute path'
    foreach ($f in @('personal-data-guard.ps1', 'install-git-hooks.ps1', 'build-stems.ps1')) {
        Assert-True ([System.IO.File]::ReadAllText((Join-Path $HooksDir $f)) -notmatch '(?<![A-Za-z])[A-Za-z]:[\\/]') "$f has no absolute path"
    }
    $group = @(($settingsText | ConvertFrom-Json).hooks.PreToolUse | Where-Object { $_.hooks[0].command -like '*personal-data-guard.ps1*' })[0]
    $handler = $group.hooks[0]
    foreach ($t in @('Write', 'Edit', 'MultiEdit', 'NotebookEdit', 'Bash', 'PowerShell')) { Assert-True (($group.matcher -split '\|') -contains $t) "matcher covers $t" $group.matcher }
    Assert-True ($handler.shell -eq 'powershell' -and $handler.onFailure -eq 'block') 'runs in powershell, onFailure block'
    $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($handler.command))
    function Invoke-Wrapper([string]$ProjectDir, $Payload) {
        return Invoke-Process 'powershell' ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand ' + $encoded) ($Payload | ConvertTo-Json -Depth 5 -Compress) @{ CLAUDE_PROJECT_DIR = $ProjectDir }
    }
    Assert-Guard 'wrapper + script: test.db refused' (Invoke-Wrapper $TmpAgents (New-Payload (Join-Path $TmpCode 'test.db'))) 2 'ODMOWA zapisu friendsheet-code/test.db'
    Assert-Guard 'wrapper + script: lib/x.dart passes' (Invoke-Wrapper $TmpAgents (New-Payload (Join-Path $TmpCode 'lib\x.dart'))) 0
    Assert-Guard 'wrapper, script missing' (Invoke-Wrapper $Outside (New-Payload (Join-Path $TmpCode 'lib\x.dart'))) 2 'BRAK SKRYPTU'
    $brokenScript = Join-Path $TmpRoot 'broken/.claude/hooks/personal-data-guard.ps1'
    foreach ($case in @(@('syntax error', "function { {{ (`n"), @('ends without exit', "`$x = 1`n"), @('throws', "throw 'boom'`n"))) {
        Write-TextFile $brokenScript $case[1]
        Assert-Guard "wrapper, script that $($case[0])" (Invoke-Wrapper (Join-Path $TmpRoot 'broken') (New-Payload (Join-Path $TmpCode 'lib\x.dart'))) 2
    }

    Write-Host "`n[.gitignore] the same block in the REAL repos (read-only check-ignore)"
    $block = [System.IO.File]::ReadAllText($BlockPath).Replace("`r`n", "`n").Trim()
    $realText = [System.IO.File]::ReadAllText($RealConfig, [System.Text.Encoding]::UTF8)
    foreach ($root in @($RealAgents, (Get-ConfigValue $realText 'vault_local_path'), (Get-ConfigValue $realText 'code_local_path'))) {
        $name = Split-Path -Leaf $root
        $file = Join-Path $root '.gitignore'
        if (-not (Test-Path -LiteralPath $file)) { Assert-True $false "$name has .gitignore"; continue }
        Assert-True ([System.IO.File]::ReadAllText($file).Replace("`r`n", "`n").Contains($block)) "$name .gitignore has the whole block"
        if (-not (Test-Path -LiteralPath (Join-Path $root '.git'))) { Write-Host "  info  $name has no .git yet -- check-ignore skipped"; continue }
        $missing = @($Listed | Where-Object { -not (Test-Ignored $root "probe/$_") }) + @($RootFolders | Where-Object { -not (Test-Ignored $root "$_/a.md") })
        Assert-True ($missing.Count -eq 0) "$name hides THE LIST" ($missing -join ', ')
        Assert-True (-not (Test-Ignored $root 'lib/backups/b.dart')) "$name does not hide lib/backups/"
        $hidden = @($UiImageNames | Where-Object { Test-Ignored $root "android/app/src/main/res/mipmap-hdpi/$_" })
        Assert-True ($hidden.Count -eq $(if ($name -eq 'friendsheet-code') { 0 } else { $UiImageNames.Count })) "$name app images: visible only in friendsheet-code" ($hidden -join ', ')
        # ISSUE-034: README screenshots -- one type, one folder, only in friendsheet-code
        Assert-True ((Test-Ignored $root 'docs/screenshots/01-lista.png') -eq ($name -ne 'friendsheet-code')) "$name README screenshot: visible only in friendsheet-code"
        $stillHidden = @('docs/screenshots/x.jpg', 'docs/screenshots/x.webp', 'docs/screenshots/x.db', 'docs/screenshots/a/x.png', 'docs/x.png') | Where-Object { -not (Test-Ignored $root $_) }
        Assert-True ($stillHidden.Count -eq 0) "$name hides everything else around the screenshots" ($stillHidden -join ', ')
    }
}
finally {
    if (Test-Path -LiteralPath $TmpRoot) { Remove-Item -LiteralPath $TmpRoot -Recurse -Force }
}

Write-Host ''
if ($script:Failures.Count -gt 0) {
    Write-Host "FAILED: $($script:Failures.Count) of $($script:Count)"
    $script:Failures | ForEach-Object { Write-Host "  - $_" }
    exit 1
}
Write-Host "PASSED: $($script:Count) of $($script:Count)"
exit 0
