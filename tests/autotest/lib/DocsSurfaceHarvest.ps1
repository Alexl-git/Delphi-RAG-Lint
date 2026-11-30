#Requires -Version 7.3
<#
  DocsSurfaceHarvest.ps1 -- how the live CLI verb list and the live IDE caption set are
  harvested for tests\autotest\run_docs_sync_guard.ps1 (checks 1 and 5). Extracted 2026-10-05.
  Since the 2026-10 featuregen cut-over there are TWO implementations: this lib, and the
  Delphi port src\tools\featuregen\FeatureGen.Live.pas that the registry checks B / C use.
  tests\autotest\run_docs_surface_harvest_lib.ps1 keeps them equal: it runs
  `featuregen dump-live` on the real repo and compares the help-verb set and the main-menu
  caption set with Get-HelpVerbList / Get-LiveMenuCaptions -ExcludeDialogButtons (with a
  seeded-difference positive control). Change a regex here and there together.

  No side effects: pure functions over text and the plugin sources on disk.
  Strict mode is set INSIDE each function, not at the top of this file: a
  top-level Set-StrictMode in a dot-sourced file runs in the CALLER's scope and
  would switch strict mode on for the whole of run_docs_sync_guard.ps1, which
  does not run under it -- a behaviour change the extraction must not make.
#>

function Get-HelpVerbList {
  param([Parameter(Mandatory)][AllowEmptyString()][string]$HelpText)
  Set-StrictMode -Version Latest
  # The check-1 anchor: a verb line is exactly two spaces, 'drag-lint', a verb.
  # UNROLLED return: callers wrap the call in @(...) (an empty result is $null).
  return @([regex]::Matches($HelpText, '(?m)^\s{2}drag-lint\s+([a-z][a-z0-9-]*)') |
             ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
}

function Get-MenuSourceText {
  param([Parameter(Mandatory)][string]$Repo)
  Set-StrictMode -Version Latest
  $editorPas = Join-Path $Repo 'src\delphi-plugin\DragLint.Plugin.Editor.pas'
  $aboutForm = Join-Path $Repo 'src\delphi-plugin\DragLint.Plugin.AboutForm.pas'
  # The Reports submenu's items are created through AddWrappedItem in Editor.pas,
  # but their CAPTIONS live in ReportText.pas's REPORT_QUESTIONS catalog and the
  # group headers in ReportGroupCaption -- a menu source like the other two.
  $reportTxt = Join-Path $Repo 'src\delphi-plugin\DragLint.Plugin.ReportText.pas'
  $menuSrc = ''
  foreach ($p in @($editorPas, $aboutForm, $reportTxt)) {
    if (Test-Path -LiteralPath $p) { $menuSrc += (Get-Content -LiteralPath $p -Raw) }
  }
  # 1.52 Cmd152 table: each command keeps its caption ('Command.Caption:= ...') in its own
  # DragLint.Plugin.Cmd.<Name>.pas unit. Read them all, in ORDINAL file-name order --
  # FeatureGen.Live.pas MenuSourceText reads the same set in the same order (parity).
  $plugDir = Join-Path $Repo 'src\delphi-plugin'
  if (Test-Path -LiteralPath $plugDir) {
    [string[]]$cmdUnits = @(Get-ChildItem -LiteralPath $plugDir -File -Filter 'DragLint.Plugin.Cmd.*.pas' |
      Where-Object { $_.Name -like 'DragLint.Plugin.Cmd.*.pas' } | ForEach-Object { $_.Name })
    [Array]::Sort($cmdUnits, [StringComparer]::Ordinal)
    foreach ($n in $cmdUnits) { $menuSrc += (Get-Content -LiteralPath (Join-Path $plugDir $n) -Raw) }
  }
  return $menuSrc
}

# Dialog buttons: a '.Caption :=' whose receiver is a variable declared as, or
# created as, a TButton / TBitBtn / TSpeedButton in the menu sources ('Go To',
# 'Fix', 'Cancel'). They are not menu items and not features. Classified by the
# SOURCE CONSTRUCT, never by the word: a menu item captioned 'OK' stays a menu
# caption. Limitation: receivers are matched by variable NAME across the three
# units, so a button variable and a menu-item variable sharing one name would
# both be classed as buttons.
function Get-DialogButtonVariableNames {
  param([Parameter(Mandatory)][AllowEmptyString()][string]$Source)
  Set-StrictMode -Version Latest
  $names = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
  foreach ($m in [regex]::Matches($Source, '(?i)\b((?:\w+\s*,\s*)*\w+)\s*:\s*T(?:Button|BitBtn|SpeedButton)\b')) {
    foreach ($n in ($m.Groups[1].Value -split ',')) { [void]$names.Add($n.Trim()) }
  }
  foreach ($m in [regex]::Matches($Source, '(?i)\b(\w+)\s*:=\s*T(?:Button|BitBtn|SpeedButton)\.Create\b')) { [void]$names.Add($m.Groups[1].Value) }
  # 'var X: TButton:= TButton.Create' also yields the type name itself.
  [void]$names.RemoveWhere([Predicate[string]]{ param($n) $n -match '^T(?:Button|BitBtn|SpeedButton)$' })
  return ,$names
}

function Get-DialogButtonCaptionRegex {
  param([Parameter(Mandatory)][AllowEmptyString()][string]$Source)
  Set-StrictMode -Version Latest
  $names = Get-DialogButtonVariableNames -Source $Source
  if ($names.Count -eq 0) { return $null }
  $alt = (@($names) | Sort-Object | ForEach-Object { [regex]::Escape($_) }) -join '|'
  return "(?i)\b(?:$alt)\.Caption\s*:=\s*'([^']+)'"
}

function Get-LiveDialogButtonCaptions {
  param([Parameter(Mandatory)][string]$Repo)
  Set-StrictMode -Version Latest
  $src = Get-MenuSourceText -Repo $Repo
  $rx = Get-DialogButtonCaptionRegex -Source $src
  if (-not $rx) { return @() }
  # UNROLLED return: callers wrap the call in @(...).
  return @([regex]::Matches($src, $rx) | ForEach-Object { $_.Groups[1].Value.Replace('&&', '&').Trim() } | Sort-Object -Unique)
}

function Get-LiveMenuCaptions {
  # -ExcludeDialogButtons (the feature registry) drops dialog-button captions;
  # without it (docs-sync check 5) the set is unchanged.
  param([Parameter(Mandatory)][string]$Repo, [switch]$ExcludeDialogButtons)
  Set-StrictMode -Version Latest
  $menuSrc = Get-MenuSourceText -Repo $Repo
  if ($ExcludeDialogButtons) {
    $rx = Get-DialogButtonCaptionRegex -Source $menuSrc
    if ($rx) { $menuSrc = [regex]::Replace($menuSrc, $rx, '') }
  }
  # Captions the plugin actually creates: menu items, section headers, the About
  # window's buttons, the REPORT_QUESTIONS catalog rows and the report group headers.
  $liveCaptions = New-Object 'System.Collections.Generic.HashSet[string]'
  foreach ($rx in @(
      "AddWrappedItem\(\s*\w+\s*,\s*'([^']+)'",
      "AddSectionHeader\(\s*\w+\s*,\s*'([^']+)'",
      "Add(?:Proc)?Button\(\s*'([^']+)'",
      "\.Caption\s*:=\s*'([^']+)'",
      "\bCaption:\s*'([^']+)'",                      # REPORT_QUESTIONS catalog rows
      "\brtk\w+\s*:\s*Result\s*:=\s*'([^']+)'",     # ReportGroupCaption headers
      "\bRegisterRow\(\s*'[^']*'\s*,\s*'([^']+)'\s*,\s*True\b")) {   # 1.52 Cmd.FieldRepo rows (hidden = False, not live); parity: FeatureGen.Live CAPTION_RES
    foreach ($m in [regex]::Matches($menuSrc, $rx)) {
      # '&&' is the Delphi escape for a literal '&' in a caption; docs write one.
      [void]$liveCaptions.Add($m.Groups[1].Value.Replace('&&', '&').Trim())
    }
  }
  return ,$liveCaptions
}

function Get-CaptionKey {
  param([Parameter(Mandatory)][AllowEmptyString()][string]$S)
  Set-StrictMode -Version Latest
  # Docs abbreviate captions on purpose ("Call Graph" for "Call Graph
  # (Butterfly)..."). Normalise both sides, then accept a prefix either way.
  $s = $S.Replace('&&', '&')
  $s = $s -replace '\.\.\.', ' '          # trailing ellipsis is decoration
  $s = $s -replace '[`*"]', ' '
  $s = $s -replace '\s+', ' '
  return $s.Trim().Trim('.', ',', ';', ':', ')', '(').ToLowerInvariant()
}

function Test-CaptionKeyMatch {
  param([Parameter(Mandatory)][AllowEmptyString()][string]$Key, [Parameter(Mandatory)][AllowEmptyCollection()][string[]]$LiveKeys)
  Set-StrictMode -Version Latest
  if (-not $Key) { return $false }
  foreach ($lk in $LiveKeys) {
    if ($lk -eq $Key -or $lk.StartsWith($Key) -or $Key.StartsWith($lk)) { return $true }
  }
  return $false
}

<#
  Get-CommandLineFlagVerbs -- v160 TESTINFRA (REV-159 D1). The `repo` verbs read many flags NOT through
  ParseArgs/TArgs but through CommandLineValue('--x', ..) / CommandLineFlag('--x') inside the routine a
  verb dispatches to; the TArgs-based flag checks never see them (D1: `repo gen-orm --db` was undocumented
  and every guard passed). This derives verb -> flags from source alone:
    0. only a routine DEFINED in the dispatcher's own unit is attributed (a cross-unit routine is not followed:\r\n       its verb attribution was measured too fuzzy to fail a build on, so the other repo units are not covered);\r\n    1. every `function|procedure Name` body in the given sources is one routine; its direct flags are the
       literals (or `NAME = '--x'` constants) handed to CommandLineValue / CommandLineFlag;
    2. a routine's flags include those of every routine of the SAME unit it names (transitive, so IndexUnitResolver counts
       for RepoOrmVerb); the two flag readers themselves are not followed;
    3. a verb is attributed a routine when the dispatcher spells the verb literal(s) in the same or the
       previous line as `Exit(<Routine>(`  (e.g. MatchText(pSub, ['gen-orm', ..]) then Exit(RepoOrmVerb(..))).
  Dispatch that goes through a predicate (IsRepoModelSub ..) names no verb literal and is NOT covered:
  the check is a floor, not a proof.
  -Sources: ordered hashtable name -> source text. Returns a hashtable verb -> sorted string[] of flags.
#>
function Get-CommandLineFlagVerbs {
  param([Parameter(Mandatory)][System.Collections.IDictionary]$Sources)
  Set-StrictMode -Version Latest
  $consts = @{}; $direct = @{}; $body = @{}; $units = @{}   # keys are "<source>|<routine>"
  foreach ($txt in $Sources.Values) {
    foreach ($m in [regex]::Matches($txt, "(?m)^\s*(\w+)\s*=\s*'(--[a-z][a-z0-9-]*)'")) { $consts[$m.Groups[1].Value] = $m.Groups[2].Value }
  }
  foreach ($src in $Sources.Keys) {
    $txt = $Sources[$src]
    $ms = @([regex]::Matches($txt, '(?m)^(?:function|procedure)\s+(\w+)'))
    for ($i = 0; $i -lt $ms.Count; $i++) {
      $end = if ($i + 1 -lt $ms.Count) { $ms[$i + 1].Index } else { $txt.Length }
      $key = "$src|$($ms[$i].Groups[1].Value)"
      $b = $txt.Substring($ms[$i].Index, $end - $ms[$i].Index)
      $body[$key] = $(if ($body.ContainsKey($key)) { $body[$key] + "`n" + $b } else { $b })
      $units[$key] = $src
    }
  }
  foreach ($key in $body.Keys) {
    $set = New-Object System.Collections.Generic.HashSet[string]
    foreach ($m in [regex]::Matches($body[$key], "CommandLine(?:Value|Flag)\(\s*(?:'(--[a-z][a-z0-9-]*)'|(\w+))")) {
      if ($m.Groups[1].Success) { [void]$set.Add($m.Groups[1].Value) }
      elseif ($consts.ContainsKey($m.Groups[2].Value)) { [void]$set.Add($consts[$m.Groups[2].Value]) }
    }
    $direct[$key] = $set
  }
  $skip = @('CommandLineValue', 'CommandLineFlag', 'DispatchRepo', 'RunRepoVerb')
  $closure = @{}
  foreach ($key in $body.Keys) {
    $seen = New-Object System.Collections.Generic.HashSet[string]; $flags = New-Object System.Collections.Generic.HashSet[string]
    $todo = New-Object System.Collections.Generic.Queue[string]; $todo.Enqueue($key); [void]$seen.Add($key)
    while ($todo.Count -gt 0) {
      $n = $todo.Dequeue()
      foreach ($fl in $direct[$n]) { [void]$flags.Add($fl) }
      foreach ($other in $body.Keys) {
        $oname = $other.Substring($other.IndexOf('|') + 1)
        if (($skip -notcontains $oname) -and -not $seen.Contains($other) -and ($units[$other] -eq $units[$key]) -and ($body[$n] -match "(?<![\w.])$([regex]::Escape($oname))\s*\(")) { [void]$seen.Add($other); $todo.Enqueue($other) }
      }
    }
    $closure[$key] = $flags
  }
  $verbs = @{}
  foreach ($dsrc in $Sources.Keys) {
    $lines = $Sources[$dsrc] -split "`r?`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -notmatch 'Exit\(') { continue }
      $win = $lines[$i]; if (($win -notmatch "'[a-z][a-z0-9-]*'") -and ($i -gt 0)) { $win = $lines[$i - 1] }
      if ($win -notmatch 'pSub') { continue }
      $called = @([regex]::Matches($lines[$i], '\b(\w+)\(') | ForEach-Object { $_.Groups[1].Value })
      $lits = @([regex]::Matches($win, "'([a-z][a-z0-9]*(?:-[a-z0-9]+)*)'") | ForEach-Object { $_.Groups[1].Value })
      foreach ($v in $lits) { foreach ($key in $closure.Keys) {
        if (($called -contains $key.Substring($key.IndexOf('|') + 1)) -and ($skip -notcontains $key.Substring($key.IndexOf('|') + 1)) -and ($units[$key] -eq $dsrc)) {
          if (-not $verbs.ContainsKey($v)) { $verbs[$v] = New-Object System.Collections.Generic.HashSet[string] }
          foreach ($fl in $closure[$key]) { [void]$verbs[$v].Add($fl) }
        }
      } }
    }
  }
  $out = @{}; foreach ($v in $verbs.Keys) { if ($verbs[$v].Count -gt 0) { $out[$v] = @($verbs[$v] | Sort-Object) } }
  return $out
}

<#
  Get-UndocumentedRepoVerbFlags -- v160 TESTINFRA. For each verb of Get-CommandLineFlagVerbs, the flags its
  routine reads that its own `drag-lint repo <verb>` --help block does not name (minus -Exempt: verb -> flags
  the shared routine reads but the verb does not consume). Returns 'verb flag' strings, sorted.
#>
function Get-UndocumentedRepoVerbFlags {
  param([Parameter(Mandatory)][hashtable]$VerbFlags, [Parameter(Mandatory)][AllowEmptyString()][string]$HelpText,
        [System.Collections.IDictionary]$Exempt = @{})
  Set-StrictMode -Version Latest
  $out = @()
  foreach ($v in ($VerbFlags.Keys | Sort-Object)) {
    $m = [regex]::Match($HelpText, "(?ms)^\s{2}drag-lint\s+repo\s+$([regex]::Escape($v))\b.*?(?=^\s{2}drag-lint\s|\z)")
    $skip = $(if ($Exempt.Contains($v)) { @($Exempt[$v]) } else { @() })
    foreach ($fl in $VerbFlags[$v]) {
      if ($skip -contains $fl) { continue }
      if (-not $m.Success -or $m.Value -notmatch ([regex]::Escape($fl) + '(?![A-Za-z0-9-])')) { $out += "$v $fl" }
    }
  }
  return $out
}
