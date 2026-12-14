<#
    build-stems.ps1 -- builds the list of stems for personal-data-guard.ps1 from the data copy (ISSUE-001).

    RUN (from the friendsheet-agents root), after every fresh copy of the data:
        powershell -NoProfile -ExecutionPolicy Bypass -File .claude/hooks/build-stems.ps1
    Reads  {personal_data_dir}/<date>/firebase-konto.json (the newest one, or -Source) -- read only
           {personal_data_dir}/rdzenie-wyjatki.txt        -- optional, written by the author or on his word
    Writes {personal_data_dir}/rdzenie-blokady.txt        -- replaced as a whole; do not edit it by hand
    Prints COUNTS ONLY, never a name: the output lands in a chat.

    WHAT GOES ON THE LIST (format: see THE STEMS in personal-data-guard.ps1)
      person     first three letters of the first name + surname stem, in both orders; the same with
                 each nickname. Three letters, because the surname next to them does the work and the
                 rest of a Polish first name changes with the case. A surname of 2-3 letters is an
                 exact word there (zmy=): as a beginning it would match half the dictionary.
      surname    alone, from 5 letters as a beginning of a word, 4 letters as an exact word; shorter
                 ones only in a pair. The author's own surname is skipped: it is public anyway (licence, commits).
      nickname   alone, from 6 letters as a beginning of a word, 4-5 letters as an exact word; shorter
                 ones only in a pair.
      phrase     the first five words of a meeting name, a note or a topic that has at least three words
                 and 12 letters: exact words, so a quoted note does not get through.
    First names alone are NOT on the list: most of them begin an ordinary word or name.

    EXCEPTIONS. rdzenie-wyjatki.txt: one line of the list per line, exactly as it stands there. For
    stems that are ordinary words. A pair with the same surname stays on the list.

    EXIT CODES: 0 = written, 1 = error (the old list stays). ASCII only.
#>

[CmdletBinding()]
param(
    [string]$ConfigPath,
    [string]$Source
)

$ErrorActionPreference = 'Stop'
$AgentsRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSCommandPath))
$ListName = 'rdzenie-blokady.txt'
$ExceptionsName = 'rdzenie-wyjatki.txt'

function Get-ConfigValue([string]$Text, [string]$Key) {
    $m = [regex]::Match($Text, '(?m)^\s*' + [regex]::Escape($Key) + '\s*:\s*"((?:[^"\\]|\\.)*)"')
    if (-not $m.Success) { return $null }
    return ($m.Groups[1].Value -replace '\\\\', '\')
}

# Lower case without Polish letters; everything that is not a letter or a digit becomes a space.
function Get-Folded([string]$Text) {
    $t = $Text.ToLowerInvariant().Replace([string][char]0x0142, 'l').Normalize([System.Text.NormalizationForm]::FormD)
    return ([regex]::Replace([regex]::Replace($t, '\p{M}', ''), '[^\p{L}\p{N}]+', ' ')).Trim()
}

# The part of a name that survives Polish cases: -ska/-ski lose the last letter, -ek/-ec/-el lose the
# syllable whose vowel disappears, other names lose a final vowel.
function Get-Stem([string]$Word) {
    if ($Word.Length -le 3) { return $Word }
    if ($Word -match '[sc]k[ai]$') { return $Word.Substring(0, $Word.Length - 1) }
    if ($Word.Length -ge 6 -and $Word -match 'e[kcl]$') { return $Word.Substring(0, $Word.Length - 2) }
    if ($Word.Length -ge 5 -and $Word -match '[aeiouy]$') { return $Word.Substring(0, $Word.Length - 1) }
    return $Word
}

try {
    $cfg = if ($ConfigPath) { $ConfigPath } else { Join-Path $AgentsRoot '.claude/rules/project-config.md' }
    $dir = Get-ConfigValue ([System.IO.File]::ReadAllText($cfg, [System.Text.Encoding]::UTF8)) 'personal_data_dir'
    if (-not $dir -or -not (Test-Path -LiteralPath $dir -PathType Container)) { throw "personal_data_dir w $cfg nie wskazuje folderu" }
    if (-not $Source) {
        $newest = Get-ChildItem -LiteralPath $dir -Directory | Where-Object { $_.Name -match '^\d{4}-\d{2}-\d{2}$' } | Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName 'firebase-konto.json' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        if (-not $newest) { throw "nie ma <data>/firebase-konto.json w $dir" }
        $Source = $newest
    }
    $data = [System.IO.File]::ReadAllText($Source, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    $collections = $data.user.collections
    $persons = @($collections.persons)
    $meetings = @($collections.meetings)
    if ($persons.Count -eq 0 -or $meetings.Count -eq 0) { throw "w kopii nie ma osob albo spotkan -- zly plik?" }

    $author = Get-Folded ((& git config user.name) + '')
    $list = [ordered]@{}
    $counts = [ordered]@{ pary = 0; nazwiska = 0; ksywki = 0; frazy = 0 }
    $onlyInPairs = 0
    function Add-Stem([string]$Stem, [string]$Kind) {
        if ($Stem -and -not $list.Contains($Stem)) { $list[$Stem] = $Kind }
    }

    foreach ($p in $persons) {
        $first = Get-Folded $p.data.firstName
        $last = Get-Folded $p.data.lastName
        $nicks = @($p.data.nicknames | Where-Object { $_ } | ForEach-Object { Get-Folded $_ })
        $surnames = @($last -split ' ' | Where-Object { $_ })
        foreach ($s in $surnames) {
            $stem = Get-Stem $s
            $inPair = if ($s.Length -le 3) { "$s=" } else { $stem }
            foreach ($n in @($first) + $nicks) {
                if (-not $n) { continue }
                $short = ($n -split ' ')[0]
                $short = $short.Substring(0, [Math]::Min(3, $short.Length))
                Add-Stem "$short $inPair" 'pary'
                Add-Stem "$inPair $short" 'pary'
            }
            if ($author -and ($author -replace ' ', '').EndsWith($s)) { $onlyInPairs++ }
            elseif ($s.Length -ge 5) { Add-Stem $stem 'nazwiska' }
            elseif ($s.Length -eq 4) { Add-Stem "=$s" 'nazwiska' }
            else { $onlyInPairs++ }
        }
        foreach ($n in $nicks) {
            $letters = ($n -replace ' ', '').Length
            if ($letters -ge 6 -and $n -notmatch ' ') { Add-Stem (Get-Stem $n) 'ksywki' }
            elseif ($letters -ge 4) { Add-Stem "=$n" 'ksywki' }
            else { $onlyInPairs++ }
        }
    }

    $texts = New-Object System.Collections.Generic.List[string]
    foreach ($m in $meetings) {
        $texts.Add([string]$m.data.name)
        foreach ($n in @($m.data.notes)) { if ($n) { $texts.Add([string]$n) } }
    }
    foreach ($p in $persons) {
        foreach ($t in @($p.collections.catch_up_topics)) { if ($t) { $texts.Add([string]$t.data.text) } }
    }
    foreach ($t in $texts) {
        $words = @((Get-Folded $t) -split ' ' | Where-Object { $_ })
        if ($words.Count -lt 3) { continue }
        $phrase = ($words | Select-Object -First 5) -join ' '
        if (($phrase -replace '[^\p{L}]', '').Length -ge 12) { Add-Stem "=$phrase" 'frazy' }
    }

    $excluded = 0
    $exceptionsFile = Join-Path $dir $ExceptionsName
    if (Test-Path -LiteralPath $exceptionsFile) {
        foreach ($line in [System.IO.File]::ReadAllLines($exceptionsFile, [System.Text.Encoding]::UTF8)) {
            $l = $line.Trim()
            if ($l -and -not $l.StartsWith('#') -and $list.Contains($l)) { $list.Remove($l); $excluded++ }
        }
    }
    foreach ($kind in $list.Values) { $counts[$kind]++ }

    $out = New-Object System.Collections.Generic.List[string]
    $out.Add('# Rdzenie blokady danych osobowych Friendsheet. Tworzy je build-stems.ps1 -- nie edytuj recznie.')
    $out.Add("# Wyjatki: $ExceptionsName obok. Ten plik nigdy nie trafia do repozytorium.")
    foreach ($kind in @($counts.Keys)) {
        $out.Add("# --- $kind")
        foreach ($stem in $list.Keys) { if ($list[$stem] -eq $kind) { $out.Add($stem) } }
    }
    $target = Join-Path $dir $ListName
    $temp = "$target.tmp"
    [System.IO.File]::WriteAllLines($temp, $out, (New-Object System.Text.UTF8Encoding($false)))
    Move-Item -LiteralPath $temp -Destination $target -Force

    Write-Host "build-stems: osob $($persons.Count), spotkan $($meetings.Count) -> rdzeni $($list.Count)"
    foreach ($kind in $counts.Keys) { Write-Host "  $kind`: $($counts[$kind])" }
    Write-Host "  wylaczone wyjatkami: $excluded; tylko w parze (za krotkie albo nazwisko autora): $onlyInPairs"
    exit 0
}
catch {
    Write-Host "build-stems: BLAD -- $($_.Exception.Message)"
    exit 1
}
