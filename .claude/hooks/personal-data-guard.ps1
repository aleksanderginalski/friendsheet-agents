<#
    personal-data-guard.ps1 -- refuses personal data in any Friendsheet repo (ISSUE-001).

    WHY IT EXISTS. The three Friendsheet repos are PUBLIC and a push cannot be taken back: git history
    and search indexes keep it. The rule (.claude/rules/personal-data.md) is prose a model can skip;
    this script is run by git and by the harness, always. Built on family-data-guard.ps1 from Grobing,
    the author's earlier app; what is different here is listed at the end of this comment.

    WHO RUNS IT
      1. git itself -- hooks pre-commit and commit-msg in each repo (install-git-hooks.ps1 puts them
         there). They stop EVERY commit: an agent's, and the author's own from VS Code.
      2. Claude Code -- PreToolUse hook (.claude/settings.json): earlier and with a better message.
         Write | Edit | MultiEdit | NotebookEdit: refuses a file whose TYPE or ROOT FOLDER marks
         personal data (THE LIST). Bash | PowerShell with `git add` or `git commit`: refuses
         `git add -f`, then checks files and content of everything that could land in a commit.
      3. A person or an agent by hand: -ScanTracked checks every tracked file of the repos.

    WHAT IT CHECKS
      FILES    THE LIST below: databases, backups, exports, tables, media, keys, real-data folders.
      BINARY   a binary file that is not a known app resource is refused: its content cannot be read.
               Includes UTF-16 text (what `>` writes in Windows PowerShell).
      CONTENT  a stem from the author's list in: added lines, new files, their paths, the commit message.
               Also a private key or a Google API key, which needs no list.
      The refusal names repo, file, line and the line number IN THE LIST -- never the word and never
      the line: the message goes back into the chat.

    THE LIST -- keep identical to personal-data.gitignore, the block in .gitignore of all repos
      databases  *.db *.db-journal *.db-wal *.db-shm *.sqlite *.sqlite3 *.sqlite-*
      backup     *.age *.tar *.zip *.7z *.rar *.gz
      exports    friendsheet_export*.json firebase-konto*.json *.html *.pdf
      tables     *.csv *.tsv *.xls *.xlsx *.ods
      media      *.jpg *.jpeg *.png *.heic *.heif *.webp *.gif *.bmp *.tif *.tiff *.dng *.mp4 *.mov
                 exception: png/jpg/jpeg/gif/webp under friendsheet-code/android/app/src/main/res/
      keys       *.jks *.keystore *.p12 *.pfx *.pem key.properties google-services.json
                 serviceAccountKey*.json *firebase-adminsdk*.json
      folders    /exports/ /backups/ /personal-data/ /real-data/ at a repo root

    THE STEMS
      file       {personal_data_dir}/rdzenie-blokady.txt; personal_data_dir comes from project-config.md.
                 Written by build-stems.ps1 from the data copy. Lives outside every repo.
      format     one stem per line; # starts a comment. UTF-8, UTF-16 with BOM, or Windows-1250.
                   zmyslonowsk      a word that STARTS with it
                   =wymyslak        exactly this word
                   ada zmyslonowsk  words one after another, each a beginning of a word; between them
                                    only spaces or punctuation, a new line, a camelCase border or a JSON
                                    key such as "lastName"
                   ada zmy=         the same, but the word with = at its end is exact (a short surname)
                   =dwa pelne slowa words one after another, each exact
      matching   Polish letters folded on both sides, case ignored, JSON escapes (backslash, u, 4 digits) read as letters.
      refused    no list, an empty list, or a stem with fewer than 3 letters/digits -> no commit at all.

    WHAT IT DOES NOT CATCH
      - a first name on its own, a short note, a stem the author excluded (rdzenie-wyjatki.txt), typos,
        an inflection that changes the stem;
      - people who are not in the data copy the list was built from;
      - what is already in the history or already pushed; lines removed by earlier commits;
      - the content of allowed images (a photo saved as an app icon);
      - a commit with --no-verify: command-guard.ps1 refuses it to agents, nothing refuses it to the
        author; a repo outside the three;
      - an edit to this script -- visible in `git diff --cached --stat` before the commit.

    PATHS. No absolute path here: friendsheet-agents is two levels above this script; the rest comes
    from .claude/rules/project-config.md. A repo folder that does not exist yet, or has no .git, has
    nothing to commit and is skipped by the commit checks (friendsheet-code before ISSUE-002).

    EXIT CODES: 0 = allow, 2 = refuse. FAIL-CLOSED: any error is also 2 -- Claude Code treats exit 1 as
    non-blocking. Messages and this file are ASCII on purpose: Windows PowerShell 5.1 reads a BOM-less
    .ps1 as ANSI.

    DIFFERENT FROM GROBING: git hooks besides the Claude hook; JSON, tables, archives and keys on THE
    LIST; unknown binary = refusal; stems of several words match across lines and JSON keys; =exact words.
#>

[CmdletBinding()]
param(
    # Tests only. Default: .claude/rules/project-config.md of the repo this script lives in.
    [string]$ConfigPath,
    # git pre-commit hook: the repo root. Checks the index of this repo.
    [string]$PreCommit,
    # git commit-msg hook: the message file.
    [string]$CommitMsg,
    # By hand: content check over all tracked files.
    [switch]$ScanTracked
)

$ErrorActionPreference = 'Stop'

$Tag = 'personal-data-guard'
$RuleRef = 'friendsheet-agents/.claude/rules/personal-data.md'
$AgentsRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSCommandPath))

$WriteTools = @('Write', 'Edit', 'MultiEdit', 'NotebookEdit')
$ShellTools = @('Bash', 'PowerShell')
$CodeRepo = 'friendsheet-code'
$UiImageExt = @('png', 'jpg', 'jpeg', 'gif', 'webp')
$UiImageDir = 'android/app/src/main/res/'
$RootFolders = @('exports', 'backups', 'personal-data', 'real-data')
$KnownBinary = '^(android/gradle/wrapper/gradle-wrapper\.jar|.+\.(ttf|otf))$'
$HookMarker = 'personal-data-guard'

$StemsFileName = 'rdzenie-blokady.txt'
$MinStemChars = 3
$MaxScanBytes = 20MB
$MaxReported = 20
$GitOpts = '-c core.quotepath=off -c color.ui=never -c core.safecrlf=false'
$DiffOpts = '-U0 --no-renames --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/'

# Built from pieces, so this file does not match itself.
$SecretRegex = New-Object System.Text.RegularExpressions.Regex(('-----BEGIN [A-Z ]*PRIV' + 'ATE KEY-----|AIz' + 'a[0-9A-Za-z_-]{35}'))

$script:ConfigText = $null
$script:ConfigFile = $null
$script:HitLines = New-Object System.Collections.Generic.List[string]
$script:HitCount = 0

# `git [-C dir | -c k=v | --option]... add|commit` -- also /usr/bin/git and git.exe
$GitAddOrCommit = '(?i)(?<![\w.-])git(?:\.exe)?(?:\s+(?:-C|-c)\s+(?:"[^"]*"|''[^'']*''|\S+)|\s+--?[a-z][\w-]*(?:=\S+)?)*\s+(add|commit)(?![\w-])'

function Write-Utf8([System.IO.Stream]$Stream, [string]$Text) {
    # UTF-8 bytes, so a path with Polish letters reaches Claude intact.
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text + "`n")
    $Stream.Write($bytes, 0, $bytes.Length)
    $Stream.Flush()
}

function Stop-Refuse([string]$Text) {
    Write-Utf8 ([Console]::OpenStandardError()) $Text
    exit 2
}

function Stop-Config([string]$Detail) {
    Stop-Refuse ($Tag + ': nie znam sciezek repo -- ' + $Detail + '.' + "`n" +
        'Skopiuj friendsheet-agents/.claude/rules/project-config.example.md do project-config.md i uzupelnij ' +
        'sciezki. Do tego czasu zapis plikow i commity sa zablokowane.')
}

function Stop-Stems([string]$Detail) {
    Stop-Refuse ($Tag + ': ' + $Detail + '.' + "`n" +
        "Lista rdzeni to $StemsFileName w personal_data_dir (project-config.md). Tworzy ja " +
        'friendsheet-agents/.claude/hooks/build-stems.ps1 z kopii danych. Do tego czasu git add/commit sa zablokowane.')
}

function Read-Stdin {
    $in = [Console]::OpenStandardInput()
    $ms = New-Object System.IO.MemoryStream
    $in.CopyTo($ms)
    return [System.Text.Encoding]::UTF8.GetString($ms.ToArray()).TrimStart([char]0xFEFF)
}

# Forward slashes, Git Bash drive paths (/c/...) to drive-letter form, relative -> against $Base,
# . and .. collapsed. Case is preserved for messages; callers compare in lower case.
function ConvertTo-GuardPath([string]$Path, [string]$Base) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $null }
    $p = $Path.Trim().Trim('"').Trim("'") -replace '\\', '/'
    if ($p -match '^/([a-zA-Z])(/.*)?$') { $p = $Matches[1] + ':' + $Matches[2] }
    if ($p -notmatch '^[a-zA-Z]:') {
        # Not a Windows path and nothing to resolve it against: outside every repo.
        if ($p.StartsWith('/') -or [string]::IsNullOrWhiteSpace($Base)) { return $p }
        $p = (ConvertTo-GuardPath $Base $null) + '/' + $p
    }
    $parts = New-Object System.Collections.Generic.List[string]
    foreach ($seg in $p.Split('/')) {
        if ($seg -eq '' -or $seg -eq '.') { continue }
        if ($seg -eq '..') {
            if ($parts.Count -gt 1) { $parts.RemoveAt($parts.Count - 1) }
            continue
        }
        $parts.Add($seg)
    }
    return ($parts -join '/')
}

function Get-ConfigValue([string]$Text, [string]$Key) {
    $m = [regex]::Match($Text, '(?m)^\s*' + [regex]::Escape($Key) +
        '\s*:\s*(?:"((?:[^"\\]|\\.)*)"|''([^'']*)''|([^\s#]+))')
    if (-not $m.Success) { return $null }
    if ($m.Groups[1].Success) { return ($m.Groups[1].Value -replace '\\\\', '\') }
    if ($m.Groups[2].Success) { return $m.Groups[2].Value }
    return $m.Groups[3].Value
}

function Get-Repos {
    $cfg = if ($ConfigPath) { $ConfigPath } else { Join-Path $AgentsRoot '.claude/rules/project-config.md' }
    if (-not (Test-Path -LiteralPath $cfg -PathType Leaf)) { Stop-Config "brak pliku $cfg" }
    $text = [System.IO.File]::ReadAllText($cfg, [System.Text.Encoding]::UTF8)
    $script:ConfigText = $text
    $script:ConfigFile = $cfg

    $roots = [ordered]@{ 'friendsheet-agents' = $AgentsRoot }
    foreach ($pair in @(@('friendsheet-vault', 'vault_local_path'), @($CodeRepo, 'code_local_path'))) {
        $value = Get-ConfigValue $text $pair[1]
        if ([string]::IsNullOrWhiteSpace($value)) { Stop-Config "brak wartosci $($pair[1]) w $cfg" }
        $value = $value.TrimEnd('\', '/')
        # A typo must not silently switch a repo off: the folder name is fixed and its parent must exist.
        if ((Split-Path -Leaf $value) -ne $pair[0]) { Stop-Config "$($pair[1]) nie wskazuje folderu $($pair[0]): $value" }
        if (-not (Test-Path -LiteralPath (Split-Path -Parent $value) -PathType Container)) {
            Stop-Config "$($pair[1]) wskazuje miejsce, ktorego nie ma: $value"
        }
        $roots[$pair[0]] = $value
    }

    $repos = @()
    foreach ($name in $roots.Keys) {
        $root = ([string]$roots[$name]).TrimEnd('\', '/')
        $repos += [pscustomobject]@{
            Name   = $name
            Root   = $root
            Norm   = (ConvertTo-GuardPath $root $null).ToLowerInvariant()
            HasGit = (Test-Path -LiteralPath (Join-Path $root '.git'))
        }
    }
    return $repos
}

function Find-Repo($Repos, [string]$GuardPath) {
    $lower = $GuardPath.ToLowerInvariant()
    foreach ($r in $Repos) {
        if ($lower.StartsWith($r.Norm + '/')) {
            return [pscustomobject]@{ Repo = $r; Rel = $GuardPath.Substring($r.Norm.Length + 1) }
        }
    }
    return $null
}

function Test-AppImage([string]$RepoName, [string]$RelLower) {
    if ($RepoName -ne $CodeRepo -or -not $RelLower.StartsWith($UiImageDir)) { return $false }
    return $UiImageExt -contains $RelLower.Substring($RelLower.LastIndexOf('.') + 1)
}

# $Rel: path relative to the repo root, forward slashes. Returns the category or $null.
function Get-PersonalCategory([string]$RepoName, [string]$Rel) {
    $rel = $Rel.ToLowerInvariant()
    $segs = $rel.Split('/')
    if ($segs.Count -gt 1 -and $RootFolders -contains $segs[0]) { return "katalog prawdziwych danych /$($segs[0])/" }

    $name = $segs[-1]
    if ($name -match '\.(db|db-journal|db-wal|db-shm|sqlite|sqlite3)$' -or $name -match '\.sqlite-') { return 'baza danych' }
    if ($name -match '\.(age|tar|zip|7z|rar|gz)$') { return 'kopia albo archiwum' }
    if ($name -match '^(friendsheet_export|firebase-konto).*\.json$') { return 'kopia danych w JSON' }
    if ($name -match '\.(html|pdf)$') { return 'eksport (HTML/PDF)' }
    if ($name -match '\.(csv|tsv|xls|xlsx|ods)$') { return 'tabela z danymi' }
    if ($name -match '\.(jks|keystore|p12|pfx|pem)$' -or $name -match '^(key\.properties|google-services\.json)$' -or
        $name -match '^serviceaccountkey.*\.json$' -or $name -match 'firebase-adminsdk.*\.json$') { return 'klucz albo haslo' }
    if ($name -match '\.(jpg|jpeg|png|heic|heif|webp|gif|bmp|tif|tiff|dng|mp4|mov)$') {
        if (Test-AppImage $RepoName $rel) { return $null }
        return 'zdjecie albo film'
    }
    return $null
}

function Test-KnownBinary([string]$RepoName, [string]$Rel) {
    $rel = $Rel.ToLowerInvariant()
    if (Test-AppImage $RepoName $rel) { return $true }
    return ($RepoName -eq $CodeRepo -and $rel -match $KnownBinary)
}

function Invoke-Git([string]$Root, [string]$Arguments) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'git'
    $psi.Arguments = "-C `"$Root`" $Arguments"
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $proc = [System.Diagnostics.Process]::Start($psi)
    # stderr read in the background: a full stderr pipe (CRLF warnings for many files) must not
    # block git while this script waits on stdout.
    $errTask = $proc.StandardError.ReadToEndAsync()
    $out = $proc.StandardOutput.ReadToEnd()
    $proc.WaitForExit()
    if ($proc.ExitCode -ne 0) { throw "git $Arguments w $Root zwrocil $($proc.ExitCode): $($errTask.Result)" }
    return $out
}

function Get-StagedPaths([string]$Root) {
    $paths = New-Object System.Collections.Generic.List[string]
    foreach ($t in (Invoke-Git $Root "$GitOpts diff --cached --name-only --no-renames -z --diff-filter=d").Split([char]0)) {
        if ($t) { $paths.Add($t) }
    }
    return , $paths
}

# Everything that could land in the next commit: the index (deletions excluded -- removing a personal
# file is the cure, not the disease) + changed and untracked files .gitignore does not hide.
# $OnlyIndex: the pre-commit hook, where git has already decided what goes in.
function Get-CommitCandidates([string]$Root, [bool]$OnlyIndex) {
    $paths = Get-StagedPaths $Root
    $untracked = New-Object System.Collections.Generic.List[string]
    $staged = $paths.Count -gt 0
    $worktree = $false
    if (-not $OnlyIndex) {
        $fields = (Invoke-Git $Root 'status --porcelain=v1 -z --untracked-files=all').Split([char]0)
        for ($i = 0; $i -lt $fields.Count; $i++) {
            $t = $fields[$i]
            if (-not $t) { continue }
            if ($t.Length -lt 4 -or $t[2] -ne ' ' -or $t.Substring(0, 2) -cnotmatch '^[ MTADRCU?!]{2}$') {
                throw "nieznany wpis git status w ${Root}: $t"
            }
            $xy = $t.Substring(0, 2)
            $path = $t.Substring(3)
            if ($xy -eq '??') { $untracked.Add($path) }
            else {
                if ($xy[0] -ne ' ') { $staged = $true }
                if ($xy[1] -ne ' ') { $worktree = $true }
            }
            if (-not $xy.Contains('D')) { $paths.Add($path) }
            # a rename or copy puts its source path in the next field (porcelain -z)
            if ($xy -cmatch '[RC]' -and $i + 1 -lt $fields.Count) { $i++ }
        }
    }
    $unique = New-Object System.Collections.Generic.List[string]
    $seen = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($p in $paths) { if ($seen.Add($p)) { $unique.Add($p) } }
    return [pscustomobject]@{ Paths = $unique; Untracked = $untracked; Staged = $staged; Worktree = $worktree }
}

# git hooks are what protects commits made outside Claude, so a repo without them may not get a commit.
function Get-MissingLock($Repo) {
    $dir = (Invoke-Git $Repo.Root 'rev-parse --git-path hooks').Trim()
    if (-not [System.IO.Path]::IsPathRooted($dir)) { $dir = Join-Path $Repo.Root $dir }
    foreach ($h in @('pre-commit', 'commit-msg')) {
        $file = Join-Path $dir $h
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return $h }
        if (-not [System.IO.File]::ReadAllText($file).Contains($HookMarker)) { return $h }
    }
    return $null
}

# --- stems --------------------------------------------------------------------------------------

# Every Latin letter with a diacritic in U+00C0..U+017F -> its ASCII base, plus the letters NFD does
# not decompose (l-stroke, d-stroke, o-slash). Built from code points, so this file stays ASCII.
function New-FoldMap {
    $toBase = @{}
    foreach ($cp in 0x00C0..0x017F) {
        $d = ([string][char]$cp).Normalize([System.Text.NormalizationForm]::FormD)
        if ($d.Length -gt 1 -and $d[0] -cmatch '^[A-Za-z]$') { $toBase[[int]$cp] = ([string]$d[0]).ToLowerInvariant() }
    }
    foreach ($pair in @(@(0x0141, 'l'), @(0x0142, 'l'), @(0x0110, 'd'), @(0x0111, 'd'), @(0x00D8, 'o'), @(0x00F8, 'o'))) {
        $toBase[[int]$pair[0]] = $pair[1]
    }
    $classes = @{}
    foreach ($c in 97..122) { $classes[$c] = New-Object System.Text.StringBuilder; [void]$classes[$c].Append([char]$c).Append([char]($c - 32)) }
    foreach ($cp in $toBase.Keys) { [void]$classes[[int][char]$toBase[$cp]].Append([char]$cp) }
    return [pscustomobject]@{ ToBase = $toBase; Classes = $classes }
}

function ConvertFrom-ListBytes([byte[]]$Bytes) {
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) {
        return [System.Text.Encoding]::Unicode.GetString($Bytes, 2, $Bytes.Length - 2)
    }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) {
        return [System.Text.Encoding]::BigEndianUnicode.GetString($Bytes, 2, $Bytes.Length - 2)
    }
    $start = 0
    if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { $start = 3 }
    try {
        return (New-Object System.Text.UTF8Encoding($false, $true)).GetString($Bytes, $start, $Bytes.Length - $start)
    }
    catch {
        # not valid UTF-8: Notepad "ANSI" on a Polish Windows
        return [System.Text.Encoding]::GetEncoding(1250).GetString($Bytes)
    }
}

# The list -> one regex. Each stem is a named group, so a hit can name its LINE IN THE LIST without
# naming the stem. Stems with the same first letter share one branch, so ~1000 stems stay fast.
# Folding and letter classes are applied to the whole list at once: one Replace per letter is much
# faster in PowerShell than a loop over characters.
function Get-Stems {
    $dir = Get-ConfigValue $script:ConfigText 'personal_data_dir'
    if ([string]::IsNullOrWhiteSpace($dir)) { Stop-Stems "brak wartosci personal_data_dir w $($script:ConfigFile)" }
    $file = Join-Path $dir $StemsFileName
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { Stop-Stems "brak listy rdzeni $file" }

    $fold = New-FoldMap
    $text = (ConvertFrom-ListBytes ([System.IO.File]::ReadAllBytes($file))).ToLowerInvariant()
    foreach ($cp in $fold.ToBase.Keys) { $text = $text.Replace([string][char]$cp, [string]$fold.ToBase[$cp]) }

    $entries = New-Object System.Collections.Generic.List[object]
    $allWords = New-Object System.Collections.Generic.List[string]
    $lines = $text -split "`r?`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $t = $lines[$i].Trim()
        if ($t -eq '' -or $t[0] -eq [char]'#') { continue }
        $exact = $t[0] -eq [char]'='
        if ($exact) { $t = $t.Substring(1).Trim() }
        if (($t -replace '[^\p{L}\p{N}]', '').Length -lt $MinStemChars) {
            Stop-Stems "linia $($i + 1) listy ma mniej niz $MinStemChars litery albo cyfry -- popraw ja w $file"
        }
        $words = $t -split '\s+'
        $tails = @(foreach ($w in $words) { if ($exact -or $w.EndsWith('=')) { '(?!\p{L})' } else { '\p{L}*' } })
        $entries.Add([pscustomobject]@{ ListLine = $i + 1; From = $allWords.Count; Tails = $tails })
        foreach ($w in $words) { $allWords.Add([regex]::Escape($w.TrimEnd('='))) }
    }
    if ($entries.Count -eq 0) { Stop-Stems "lista $file nie ma zadnego rdzenia" }

    # letters -> private-use characters -> classes; in two steps, or a class would be replaced again
    $wordMark = [string][char]0xF000
    $joined = $allWords -join $wordMark
    foreach ($c in 97..122) { $joined = $joined.Replace([string][char]$c, [string][char](0xE000 + $c)) }
    foreach ($c in 97..122) { $joined = $joined.Replace([string][char](0xE000 + $c), '[' + $fold.Classes[$c].ToString() + ']') }
    $patterns = $joined.Split([char]0xF000)

    # between two words of one stem: spaces and punctuation (also a new line), optionally a JSON key,
    # or the border inside someSurname
    $sep = '(?:[^\p{L}\p{N}]{1,40}(?:(?:first|last|sur)_?[nN]ame[^\p{L}\p{N}]{1,40})?|(?<=\p{Ll})(?=\p{Lu}))'
    $branches = [ordered]@{}
    for ($k = 0; $k -lt $entries.Count; $k++) {
        $e = $entries[$k]
        $body = @(for ($w = 0; $w -lt $e.Tails.Count; $w++) { $patterns[$e.From + $w] + $e.Tails[$w] }) -join $sep
        $head = if ($body[0] -eq [char]'[') { $body.Substring(0, $body.IndexOf(']') + 1) }
        elseif ($body[0] -eq [char]'\') { $body.Substring(0, 2) }
        else { $body.Substring(0, 1) }
        if (-not $branches.Contains($head)) { $branches[$head] = New-Object System.Collections.Generic.List[string] }
        $branches[$head].Add("(?<s$k>" + $body.Substring($head.Length) + ')')
    }
    $alts = foreach ($head in $branches.Keys) { $head + '(?:' + ($branches[$head] -join '|') + ')' }
    # word start: no letter before, or a lower-case letter followed by an upper-case one (camelCase)
    $pattern = '(?:(?<!\p{L})|(?<=\p{Ll})(?=\p{Lu}))(?:' + ($alts -join '|') + ')'
    $regex = New-Object System.Text.RegularExpressions.Regex($pattern, [System.Text.RegularExpressions.RegexOptions]::CultureInvariant)
    return [pscustomobject]@{ Regex = $regex; Entries = $entries }
}

# --- content check ------------------------------------------------------------------------------

# JSON written by some tools spells Polish letters as escapes. Offsets change, line numbers do not.
$UnescapeEvaluator = [System.Text.RegularExpressions.MatchEvaluator] {
    param($m)
    $cp = [Convert]::ToInt32($m.Groups[1].Value, 16)
    if ($cp -lt 0x20) { return $m.Value }
    return [string][char]$cp
}

function ConvertFrom-JsonEscapes([string]$Text) {
    if ($Text.IndexOf('\u', [System.StringComparison]::Ordinal) -lt 0) { return $Text }
    return [regex]::Replace($Text, '\\u([0-9a-fA-F]{4})', $UnescapeEvaluator)
}

function Get-ListLine($Matcher, $Match) {
    for ($k = 0; $k -lt $Matcher.Entries.Count; $k++) {
        if ($Match.Groups["s$k"].Success) { return $Matcher.Entries[$k].ListLine }
    }
    return 0
}

function Get-Masked($Matcher, [string]$Text) {
    return $Matcher.Regex.Replace($Text, '***')
}

function Add-HitLine([string]$Line) {
    $script:HitCount++
    if ($script:HitLines.Count -lt $MaxReported) { $script:HitLines.Add($Line) }
}

# Every hit in $Text. $LineNumbers: the real line number of each line of $Text (a diff); without it
# the lines are counted from 1. $Where is already masked.
function Add-TextHits($Matcher, [string]$Where, [string]$Text, $LineNumbers = $null) {
    if (-not $Text) { return }
    $Text = ConvertFrom-JsonEscapes $Text
    foreach ($kind in @('stem', 'secret')) {
        $regex = if ($kind -eq 'stem') { $Matcher.Regex } else { $SecretRegex }
        $m = $regex.Match($Text)
        $line = 1
        $pos = 0
        while ($m.Success) {
            if ($script:HitLines.Count -ge $MaxReported) { $script:HitCount++; $m = $m.NextMatch(); continue }
            $nl = $Text.IndexOf([char]10, $pos)
            while ($nl -ge 0 -and $nl -lt $m.Index) { $line++; $nl = $Text.IndexOf([char]10, $nl + 1) }
            $pos = $m.Index
            $shown = if ($null -ne $LineNumbers) { $LineNumbers[$line - 1] } else { $line }
            $what = if ($kind -eq 'stem') { "linia $(Get-ListLine $Matcher $m) listy" } else { 'klucz prywatny albo klucz API' }
            Add-HitLine "  - ${Where}:$shown ($what)"
            $m = $m.NextMatch()
        }
    }
}

function Add-PathHit($Matcher, $Repo, [string]$Rel) {
    $m = $Matcher.Regex.Match($Rel)
    if ($m.Success) { Add-HitLine ("  - nazwa pliku $($Repo.Name)/" + (Get-Masked $Matcher $Rel) + " (linia $(Get-ListLine $Matcher $m) listy)") }
}

function Add-BinaryHit([string]$Where) {
    Add-HitLine "  - $Where (plik binarny albo tekst w UTF-16 -- tresci nie umiem sprawdzic; tekst zapisz w UTF-8)"
}

# A text file from disk. A zero byte in the first 8000 bytes = binary, the same test git uses.
function Add-FileHits($Matcher, $Repo, [string]$Rel, [string]$FullPath) {
    $where = if ($Repo) { "$($Repo.Name)/" + (Get-Masked $Matcher $Rel) } else { Get-Masked $Matcher $Rel }
    $info = Get-Item -LiteralPath $FullPath -Force -ErrorAction SilentlyContinue
    if (-not $info -or $info.PSIsContainer) { return }
    if ($info.Length -gt $MaxScanBytes) {
        Add-HitLine "  - $where (plik wiekszy niz $($MaxScanBytes / 1MB) MB -- tresci nie sprawdzono)"
        return
    }
    $bytes = [System.IO.File]::ReadAllBytes($FullPath)
    if ([Array]::IndexOf($bytes, [byte]0, 0, [Math]::Min($bytes.Length, 8000)) -ge 0) {
        if (-not $Repo -or -not (Test-KnownBinary $Repo.Name $Rel)) { Add-BinaryHit $where }
        return
    }
    Add-TextHits $Matcher $where ([System.Text.Encoding]::UTF8.GetString($bytes))
}

function ConvertFrom-DiffPath([string]$Text) {
    $t = $Text.TrimEnd([char]9)
    if ($t.StartsWith('"') -and $t.EndsWith('"') -and $t.Length -ge 2) {
        $t = $t.Substring(1, $t.Length - 2) -replace '\\t', "`t" -replace '\\"', '"' -replace '\\\\', '\'
    }
    if ($t -eq '/dev/null') { return $null }
    if ($t.StartsWith('b/')) { return $t.Substring(2) }
    return $t
}

# Lines added in a `git diff -U0` output. They are joined per file, so a name split over two lines is
# found; a line "x" between hunks keeps lines that are not neighbours apart.
function Add-DiffHits($Matcher, $Repo, [string]$DiffText) {
    if (-not $DiffText) { return }
    $DiffText = ConvertFrom-JsonEscapes $DiffText
    if (-not $Matcher.Regex.IsMatch($DiffText) -and -not $SecretRegex.IsMatch($DiffText)) { return }
    $file = $null
    $inHunk = $false
    $newLine = 0
    $sb = New-Object System.Text.StringBuilder
    $numbers = New-Object System.Collections.Generic.List[int]
    foreach ($raw in ($DiffText + "`ndiff --git end").Split([char]10)) {
        $l = $raw.TrimEnd([char]13)
        if ($l.StartsWith('diff --git ')) {
            if ($file -and $numbers.Count -gt 0) {
                Add-TextHits $Matcher ("$($Repo.Name)/" + (Get-Masked $Matcher $file)) $sb.ToString() $numbers
            }
            [void]$sb.Clear()
            $numbers.Clear()
            $file = $null
            $inHunk = $false
            continue
        }
        if ($l -match '^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@') {
            $inHunk = $true
            $newLine = [int]$Matches[1]
            [void]$sb.Append("x`n")
            $numbers.Add($newLine)
            continue
        }
        if (-not $inHunk) {
            if ($l.StartsWith('+++ ')) { $file = ConvertFrom-DiffPath $l.Substring(4) }
            continue
        }
        if ($l.Length -eq 0) { continue }
        if ($l[0] -eq [char]'+') {
            [void]$sb.Append($l, 1, $l.Length - 1).Append("`n")
            $numbers.Add($newLine)
            $newLine++
        }
        elseif ($l[0] -eq [char]' ') { $newLine++ }
    }
}

# Binary files in a diff: numstat prints "-<tab>-<tab>path".
function Add-BinaryDiffHits($Matcher, $Repo, [string]$Which) {
    foreach ($t in (Invoke-Git $Repo.Root "$GitOpts diff $Which --numstat --no-renames -z --diff-filter=d").Split([char]0)) {
        if ($t.StartsWith("-`t-`t")) {
            $rel = $t.Substring(4)
            if (-not (Test-KnownBinary $Repo.Name $rel)) { Add-BinaryHit ("$($Repo.Name)/" + (Get-Masked $Matcher $rel)) }
        }
    }
}

function Add-RepoContentHits($Matcher, $Repo, $State) {
    foreach ($p in $State.Paths) { Add-PathHit $Matcher $Repo ($p -replace '\\', '/') }
    if ($State.Staged) {
        Add-DiffHits $Matcher $Repo (Invoke-Git $Repo.Root "$GitOpts diff --cached $DiffOpts")
        Add-BinaryDiffHits $Matcher $Repo '--cached'
    }
    if ($State.Worktree) {
        Add-DiffHits $Matcher $Repo (Invoke-Git $Repo.Root "$GitOpts diff $DiffOpts")
        Add-BinaryDiffHits $Matcher $Repo ''
    }
    foreach ($u in $State.Untracked) {
        $rel = $u -replace '\\', '/'
        Add-FileHits $Matcher $Repo $rel (Join-Path $Repo.Root $rel)
    }
}

# The command text (commit message in -m or in a heredoc) and a message file given with -F <file>.
function Add-CommandHits($Matcher, [string]$Command, $GitCalls, [string]$Cwd) {
    $m = $Matcher.Regex.Match($Command)
    if ($m.Success) { Add-HitLine "  - tekst komendy, np. opis commita (linia $(Get-ListLine $Matcher $m) listy)" }
    foreach ($call in $GitCalls) {
        if ($call.Groups[1].Value.ToLowerInvariant() -ne 'commit') { continue }
        $rest = $Command.Substring($call.Index + $call.Length)
        $cut = $rest.IndexOfAny([char[]]";&|`r`n")
        if ($cut -ge 0) { $rest = $rest.Substring(0, $cut) }
        foreach ($f in [regex]::Matches($rest, '(?:^|\s)(?:-F|--file)(?:\s+|=)("[^"]*"|''[^'']*''|\S+)')) {
            $value = $f.Groups[1].Value.Trim('"').Trim("'")
            if ($value -eq '-') { continue }
            $path = ConvertTo-GuardPath $value $Cwd
            if (-not $path -or -not (Test-Path -LiteralPath $path -PathType Leaf)) {
                Stop-Refuse ("${Tag}: ODMOWA 'git commit -F' -- nie znalazlem pliku opisu commita '$value', wiec nie umiem go sprawdzic." + "`n" +
                    'Uzyj -m albo -F - z heredoc w tej samej komendzie (tekst komendy jest sprawdzany).')
            }
            Add-FileHits $Matcher $null "plik opisu commita $value" $path
        }
    }
}

# --- refusals -----------------------------------------------------------------------------------

function Get-FileFindings($Repo, $Paths) {
    foreach ($p in $Paths) {
        $rel = $p -replace '\\', '/'
        $category = Get-PersonalCategory $Repo.Name $rel
        if ($category) { "  - $($Repo.Name)/$rel ($category)" }
    }
}

function Stop-Files($Found) {
    Stop-Refuse (@(
        "${Tag}: ODMOWA commita -- w repo leza pliki, ktore wygladaja na prawdziwe dane albo klucze:"
    ) + $Found + @(
        "Przenies je poza repo. Dane zyja tylko w aplikacji, w zaszyfrowanej kopii i w personal_data_dir ($RuleRef).",
        'Plik juz w indeksie wyjmuje autor: git restore --staged <plik>. Wyjatkow nie dopisuj bez decyzji autora.'
    ) -join "`n")
}

function Stop-Content {
    $more = $script:HitCount - $script:HitLines.Count
    $lines = @("${Tag}: ODMOWA commita -- tresc pasuje do listy rdzeni ($StemsFileName) albo nie da sie jej sprawdzic:") + $script:HitLines
    if ($more -gt 0) { $lines += "  ... i jeszcze $more" }
    $lines += @(
        'Straznik nie pokazuje slowa ani linii: lista nie trafia do rozmowy.',
        "Popraw te miejsca -- dane testowe i przyklady tylko z wymyslonymi osobami ($RuleRef).",
        'Falszywe trafienie: zglos autorowi "plik:linia, linia N listy". Wyjatek dopisuje sie w rdzenie-wyjatki.txt, po jego zgodzie. Nie obchodz straznika.'
    )
    Stop-Refuse ($lines -join "`n")
}

# --- main ---------------------------------------------------------------------------------------

try {
    if ($PreCommit) {
        $norm = (ConvertTo-GuardPath $PreCommit $null).ToLowerInvariant()
        $repo = Get-Repos | Where-Object { $_.Norm -eq $norm } | Select-Object -First 1
        if (-not $repo) { Stop-Config "hook wywolany z repo spoza project-config.md: $PreCommit" }
        $state = Get-CommitCandidates $repo.Root $true
        $found = @(Get-FileFindings $repo $state.Paths)
        if ($found.Count -gt 0) { Stop-Files $found }
        Add-RepoContentHits (Get-Stems) $repo $state
        if ($script:HitCount -gt 0) { Stop-Content }
        exit 0
    }

    if ($CommitMsg) {
        $null = Get-Repos
        $text = [System.IO.File]::ReadAllText($CommitMsg, [System.Text.Encoding]::UTF8)
        # `git commit -v` puts the diff below this line; git cuts it off, and it may show removed names
        $cut = $text.IndexOf('# ------------------------ >8 ------------------------', [System.StringComparison]::Ordinal)
        if ($cut -ge 0) { $text = $text.Substring(0, $cut) }
        Add-TextHits (Get-Stems) 'opis commita' $text
        if ($script:HitCount -gt 0) { Stop-Content }
        exit 0
    }

    if ($ScanTracked) {
        $repos = @(Get-Repos | Where-Object { $_.HasGit })
        $matcher = Get-Stems
        $files = 0
        $found = @()
        foreach ($r in $repos) {
            $paths = @((Invoke-Git $r.Root 'ls-files -z').Split([char]0) | Where-Object { $_ })
            $files += $paths.Count
            $found += @(Get-FileFindings $r $paths)
            foreach ($rel in $paths) {
                Add-PathHit $matcher $r $rel
                Add-FileHits $matcher $r $rel (Join-Path $r.Root $rel)
            }
        }
        $total = $script:HitCount + $found.Count
        $out = @("${Tag} -ScanTracked: $files sledzonych plikow w $($repos.Count) repo, rdzeni na liscie: $($matcher.Entries.Count), trafien: $total") + $found + $script:HitLines
        if ($script:HitCount -gt $script:HitLines.Count) { $out += "  ... i jeszcze $($script:HitCount - $script:HitLines.Count)" }
        Write-Utf8 ([Console]::OpenStandardOutput()) ($out -join "`n")
        if ($total -gt 0) { exit 1 }
        exit 0
    }

    $raw = Read-Stdin
    if ([string]::IsNullOrWhiteSpace($raw)) { throw 'puste wejscie -- brak JSON-a na stdin' }
    $hook = $raw | ConvertFrom-Json
    $tool = [string]$hook.tool_name
    $toolInput = $hook.tool_input

    if ($WriteTools -contains $tool) {
        $path = [string]$toolInput.file_path
        if (-not $path) { $path = [string]$toolInput.notebook_path }
        if (-not $path) { throw "brak file_path/notebook_path w wejsciu narzedzia $tool -- nie wiem, co sprawdzic" }

        $hit = Find-Repo (Get-Repos) (ConvertTo-GuardPath $path ([string]$hook.cwd))
        if ($hit) {
            $category = Get-PersonalCategory $hit.Repo.Name $hit.Rel
            if ($category) {
                Stop-Refuse (@(
                    "${Tag}: ODMOWA zapisu $($hit.Repo.Name)/$($hit.Rel)",
                    "Powod: $category -- prawdziwe dane i klucze nigdy nie trafiaja do zadnego repo Friendsheet ($RuleRef).",
                    'Zamiast tego: dane testowe tylko z wymyslonymi osobami; plik roboczy w katalogu tymczasowym POZA repo.',
                    'Jesli to naprawde nie sa dane (np. grafika aplikacji), wyjatek dopisuje sie swiadomie -- w tym skrypcie i w .gitignore -- po decyzji autora.'
                ) -join "`n")
            }
        }
        exit 0
    }

    if ($ShellTools -contains $tool) {
        $command = [string]$toolInput.command
        $gitCalls = [regex]::Matches($command, $GitAddOrCommit)
        if ($gitCalls.Count -eq 0) { exit 0 }

        foreach ($call in $gitCalls) {
            if ($call.Groups[1].Value.ToLowerInvariant() -ne 'add') { continue }
            $rest = $command.Substring($call.Index + $call.Length)
            $cut = $rest.IndexOfAny([char[]]";&|`r`n")
            if ($cut -ge 0) { $rest = $rest.Substring(0, $cut) }
            if ($rest -match '(?i)(^|\s)(--force|-[a-z]*f[a-z]*)(?=\s|$)') {
                Stop-Refuse ("${Tag}: ODMOWA 'git add -f/--force' -- wymuszone dodanie omija .gitignore, ktory chroni dane ($RuleRef)." + "`n" +
                    'Jesli plik naprawde musi wejsc do repo, autor dodaje go sam, po sprawdzeniu.')
            }
        }

        # FILES first: a quicker and more exact refusal than the content check. Pathspecs are not parsed
        # on purpose: `.`, `-A`, `-u`, `-C`, `commit -am` all end up in the same place.
        $found = @()
        $states = @()
        foreach ($r in (Get-Repos | Where-Object { $_.HasGit })) {
            $missing = Get-MissingLock $r
            if ($missing) {
                Stop-Refuse ("${Tag}: ODMOWA -- repo $($r.Name) nie ma blokady gita (brak hooka $missing), wiec commit spoza Claude'a przeszedlby bez sprawdzenia." + "`n" +
                    'Uruchom: powershell -NoProfile -File friendsheet-agents/.claude/hooks/install-git-hooks.ps1')
            }
            $state = Get-CommitCandidates $r.Root $false
            $states += [pscustomobject]@{ Repo = $r; State = $state }
            $found += @(Get-FileFindings $r $state.Paths)
        }
        if ($found.Count -gt 0) { Stop-Files $found }

        $matcher = Get-Stems
        Add-CommandHits $matcher $command $gitCalls ([string]$hook.cwd)
        foreach ($s in $states) { Add-RepoContentHits $matcher $s.Repo $s.State }
        if ($script:HitCount -gt 0) { Stop-Content }
        exit 0
    }

    exit 0
}
catch {
    Stop-Refuse ("${Tag}: blad straznika -- $($_.Exception.Message)" + "`n" +
        'Straznik blokuje, gdy nie umie sprawdzic (fail-closed). Napraw .claude/hooks/personal-data-guard.ps1 albo jego wejscie.')
}
