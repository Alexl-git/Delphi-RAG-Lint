<#
  run_extractor_version_guard.ps1 -- if you change what the indexer EXTRACTS,
  you must bump DRAGLINT_EXTRACTOR_VERSION.

  WHY THIS EXISTS. The indexer fingerprint used to embed DRAGLINT_VERSION, the
  product version, so every release re-parsed every database whether or not
  extraction had changed -- ~7,000 library files plus every project index, for
  releases that changed nothing the parser sees. Splitting the two makes routine
  version bumps free.

  It also introduces a NEW failure mode, and it is the worse one: change an
  extractor and FORGET to bump DRAGLINT_EXTRACTOR_VERSION, and every existing
  index keeps its old parses SILENTLY. The index then looks complete and answers
  confidently with fewer results -- exactly the failure the fingerprint mechanism
  exists to prevent. A redundant re-parse costs time; a stale parse costs trust.

  THIS SUITE IS THE PRICE OF THAT SPLIT. It hashes the extraction-relevant
  sources and compares against a checked-in baseline:

    hash unchanged                      -> PASS
    hash changed, version bumped        -> PASS, and it prints the line to paste
                                           into the baseline
    hash changed, version NOT bumped    -> FAIL   <-- the whole point

  WHAT COUNTS AS EXTRACTION: the parsers, the preprocessor (it decides which
  branches are parsed at all), the indexer, the storage WRITE side, and --
  since 2026-09-21, spec 10.3 -- src\doc\DRagLint.Doc.SymbolFacts.pas, the
  local-facts analyzer the indexer calls per routine to decide what
  symbol_facts CONTAINS. It lives under src\doc and is named for the doc
  engine, but it runs INSIDE a walk, so a change to it leaves stored facts
  rows stale in exactly the way a parser change leaves stored parses stale.
  Not the lint rules, not the rest of the doc engine, not the LSP or the IDE
  plugin -- nothing downstream of the index can make a stored parse wrong.

  WHEN IT FAILS LEGITIMATELY (you did change an extractor):
    1. bump DRAGLINT_EXTRACTOR_VERSION in src\core\DRagLint.Core.Model.pas
    2. re-run this suite and paste the printed line into
       tests\extractor-version.baseline
    3. expect every index to re-parse once -- that is the point

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build

$ErrorActionPreference = 'Stop'; $fail = $false
# v165 EXT-PIN X16: every hashed span is reduced to its CODE first (comments dropped, directives and
# strings kept, whitespace collapsed) -- a comment-only edit no longer forces a re-pin. See the PascalCodeOnly block below.
# >>> PascalCodeOnly (v165 EXT-PIN X16) -- kept IDENTICAL in run_extractor_version_guard.ps1 and
# the resolver guard twin DLT.T4cs5.ResolverVersionGuard (DLTester DLT.T3s5.X16CommentEditGuard asserts it). Inline, not a lib: runners copy
# a guard alone into a scratch tree (P1_guard_drift, v156_FIXRA, BK-TOOLING). Comments dropped ( // { } (* *) ),
# {$..} / (*$..*) directives and '...' strings kept verbatim, whitespace + comment runs collapse to one space.
$script:PascalCodeOnlyRx = [regex]::new(
  "('''(?=[ \t]*\r?\n)[\s\S]*?\r?\n[ \t]*'''|'[^'\r\n]*')" +   # 1: string literal, Delphi 12 ''' multi-line form first (kept)
  "|(\{\$[^}]*\}|\(\*\$[\s\S]*?\*\))" +                   # 2: compiler directive (kept)
  "|((?:\s|//[^\r\n]*|\{(?!\$)[^}]*\}|\(\*(?!\$)[\s\S]*?\*\))+)",   # 3: whitespace / comments -> one space
  [System.Text.RegularExpressions.RegexOptions]::Compiled)

function ConvertTo-PascalCodeOnly([string]$Text) {
  if ([string]::IsNullOrEmpty($Text)) { return '' }
  $out = $script:PascalCodeOnlyRx.Replace($Text, {
      param($m)
      if ($m.Groups[3].Success) { ' ' } else { $m.Value }
    })
  return $out.Trim()
}
# <<< PascalCodeOnly
function Check($n,$ok,$detail=''){ Write-Host ("[{0}] {1}{2}" -f (@('FAIL','PASS')[[int]$ok]),$n,$(if($detail){" -- $detail"}else{''})) -ForegroundColor (@('Red','Green')[[int]$ok]); if(-not $ok){$script:fail=$true} }

$repo     = (Resolve-Path "$PSScriptRoot\..\..").Path
$baseline = Join-Path $repo 'tests\extractor-version.baseline'
$modelPas = Join-Path $repo 'src\core\DRagLint.Core.Model.pas'

# --- the declared extractor version ----------------------------------------
$m = Select-String -Path $modelPas -Pattern "DRAGLINT_EXTRACTOR_VERSION\s*=\s*'([^']+)'"
Check 'DRAGLINT_EXTRACTOR_VERSION is declared' ($null -ne $m) $modelPas
if ($null -eq $m) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
$version = $m.Matches[0].Groups[1].Value

# --- hash the extraction surface -------------------------------------------
# Sorted by relative path so the digest cannot depend on enumeration order.
$roots = @('src\parser', 'src\preprocess', 'src\index')
$files = @()
foreach ($r in $roots) {
  $p = Join-Path $repo $r
  if (Test-Path $p) { $files += @(Get-ChildItem $p -Recurse -File -Filter *.pas) }
}
$files += @(Get-ChildItem (Join-Path $repo 'src\core') -File -Filter 'DRagLint.Core.Indexer.pas')
# Purity v2 (spec 10.3): the local-facts analyzer is called by the indexer --
# TSymbolFactsAnalyzer.Analyze, from TIndexer.IndexFile, its result written
# straight out through PutSymbolFacts -- and it decides what symbol_facts
# CONTAINS. A change to it makes every stored facts row stale exactly as a
# parser change makes every stored parse stale, and until it joined this list
# nothing billed for that. Joined 2026-09-21.
$files += @(Get-ChildItem (Join-Path $repo 'src\doc') -File -Filter 'DRagLint.Doc.SymbolFacts.pas')
# Taint T1 (2026-10-27, owner Q5): the CFG builder, the solver and the lattice
# units now decide STORED rows -- DRagLint.Index.DataFlowFacts builds every
# data_flows row from TCfgBuilder + TDataFlowSolver + TRoutineVarTable at index
# time -- and Flow.Lattices already decided symbol_facts (TRoutineVarTable in
# SymbolFacts since ADP2 T4) without being billed. A change to any of the three
# is an extractor change from 1.26.0 on.
foreach ($a in @('DRagLint.Analysis.Cfg.pas', 'DRagLint.Analysis.DataFlow.pas', 'DRagLint.Analysis.Flow.Lattices.pas')) {
  $files += @(Get-ChildItem (Join-Path $repo 'src\analysis') -File -Filter $a)
}
# 152b ST O5 (2026-11-11): DRagLint.Storage.FileMembership.pas sets the FireDAC connection's
# StrsTrim := False, which decides whether a stored TEXT value keeps its trailing spaces -- a
# change to it changes stored rows, so it is extraction surface (joined with extractor 1.37.0).
$files += @(Get-ChildItem (Join-Path $repo 'src\storage') -File -Filter 'DRagLint.Storage.FileMembership.pas')
# v163 EXT-PIN.3 (2026-12-01): DRagLint.Storage.Schema.pas holds the DDL of every stored table --
# a column added, dropped or retyped there changes what a stored row CAN hold, so the whole file
# is extraction surface (joined with extractor 1.63.0, hash-only re-pin).
$files += @(Get-ChildItem (Join-Path $repo 'src\storage') -File -Filter 'DRagLint.Storage.Schema.pas')
# v165 EXT-PIN (CLI-TAILS item 7, 2026-12-03): src\index is hashed whole, but not every unit in it runs
# inside an index walk. These never write an index row; a change to them must not cost a re-parse. A unit
# joins this list ONLY with a reason, and the check below fails if any HASHED unit names it in code (a
# uses clause, a call) -- then it is on the extraction path after all and must come back into the hash.
$notExtraction = [ordered]@{
  'src\index\DRagLint.Index.Reconcile.pas' = 'reconcile-project: compares a .dproj / .dpr / .dpk member list with the compile closure; read-only analysis (its --apply edits the project file). With --db it decides which project members get indexed (the coherence phase), but the rows themselves come from hashed code (TIndexer / parser); it emits no row of its own'
}
$files = @($files | Where-Object { -not $notExtraction.Contains($_.FullName.Substring($repo.Length + 1)) })
$exclUsers = @(); $codeCache = @{}   # full path -> code-only text (X16), reused by the digest below
foreach ($x in $notExtraction.Keys) {
  $unitRx = '\b' + [regex]::Escape([IO.Path]::GetFileNameWithoutExtension($x)) + '\b'
  foreach ($f in $files) {
    if (-not $codeCache.ContainsKey($f.FullName)) { $codeCache[$f.FullName] = ConvertTo-PascalCodeOnly ([IO.File]::ReadAllText($f.FullName)) }
    if ($codeCache[$f.FullName] -match $unitRx) { $exclUsers += "$($f.Name) -> $x" }
  }
}
Check 'no hashed unit uses a unit excluded as not-extraction' ($exclUsers.Count -eq 0) `
  $(if ($exclUsers.Count) { ($exclUsers -join '; ') + '  -- remove it from $notExtraction' } else { "$($notExtraction.Count) excluded with a reason" })

# F3 (deep review 2026-10-25): the storage WRITE side decides what a stored row
# CONTAINS (receiver_text, member_accesses.mode, ...), so it is part of the
# extraction surface -- but hashing all of Storage.SQLite.pas would trip this
# guard (and demand a ~5 h re-parse) on every READER change. So it is sliced by
# routine, as the resolver guard twin does: only the emit routines below.
# Resolve writers (Resolve*, UpsertCallEdge) are the RESOLVER guard's surface
# (tests\resolver-surface.txt) and are deliberately not repeated here.
# DRIFT: a new top-level Upsert*/Put*/Insert*/Write* routine in the file that is
# in neither list fails the guard, so a new writer cannot silently stay outside.
$storagePas   = 'src\storage\DRagLint.Storage.SQLite.pas'
$emitRoutines = @('UpsertSymbol','UpsertReference','UpsertDiBinding','UpsertStringLiteral',
                  'UpsertChunk','UpsertSymbolDoc','PutSymbolFacts','PutEffectFacts',
                  'InsertCompilerFinding','UpsertUnitUse','WriteMemberAccess',
                  'PutDataFlows',   # 2026-10-27 taint T0: data_flows rows (per-routine facts, file tx)
                  'PutFileFacts',   # 2026-11-09 149 EX2: file_includes / dfm_objects / pp_regions rows (file tx); 150 PP: + pp_directives
                  'PutProjectSettings',   # 2026-11-09 150 EX3: project_settings rows of a .dpr / .dpk (file tx)
                  'PutDfmNav',   # 2026-11-10 150 Y2: dfm_nav_nodes / dfm_nav_props rows of a .dfm (file tx)
                  'PutExtFacts',   # 2026-11-26 1.56 EXT-S: symbol_extras / ds_field_accesses / loop_facts / call_literal_args rows (file tx)
                  'PutIncVariants',   # 2026-11-17 152 EXTINC: inc_variants rows, one per distinct inclusion context of an .inc (file tx)
                  'PutCondFacts',   # 2026-12-04 1.67 COND-EXT: file_conditionals / file_build rows of a host unit (file tx)
                  'PutInactiveIncludes',   # 2026-12-13 1.69 COND-SEL-INACT: file_includes_inactive rows of a host unit (file tx)
                  'PutIncludeRegions',   # 2026-12-13 1.69 PP-INC: pp_inc_hosts / pp_inc_variants / pp_inc_regions rows of a host unit (file tx)
                  'IncRegionSig',   # 2026-12-13 1.69 PP-INC: the digest that decides which pp_inc_variants row a host shares
                  'PairIncludeImplHalf',   # 2026-12-13 1.69 INC-QNAME: an include's routine body written onto its interface declaration (file tx)
                  'GetIncludeHostUnit',    # 2026-12-13 1.69 INC-QNAME: a reader the PARSE depends on -- the host unit an include is qualified / parented under
                  # v163 EXT-PIN.3 (2026-12-01): helpers that decide what the writers above STORE, though
                  # their names are not Upsert*/Put*/Insert*/Write* (so the drift check never saw them):
                  'ExtFactsSql','ExtUpsertSql',          # the SQL text PutExtFacts runs (columns, upsert keys)
                  'SymbolFingerprintFields','FieldsDigest','LoadSymbolClaims','FinishSymbolClaims',   # X1: which symbol rows an incremental run keeps vs rewrites
                  'PrepareStatements',                   # the prepared emit statements (SQL text of every writer)
                  'Migrate')                             # DDL applied to an existing DB (columns a row can hold)
# v163 EXT-PIN.3 (2026-12-01): column-list CONSTANTS. A top-level const block is not a routine; the
# routine slicer above attaches it to whichever routine header PRECEDES it, so it was hashed only by
# accident of position (EXT_*_COLS sat inside the PutDataFlows span; SYMBOL_FACTS_BASE_COLS sits before
# the first header and was in no span at all). So constants are hashed by DECLARATION SPAN, by name
# pattern, independent of position: every declaration in Storage.SQLite whose name matches $ConstRx,
# from its `NAME ... =` line through the first line that ends in ';' (trailing // comment ignored).
# Pattern-based on purpose: a new *_COLS / EXT_*_PARAMS constant joins the hash without a list edit.
$ConstRx   = [regex]'^\s*([A-Z][A-Z0-9_]*(_COLS|_PARAMS))\s*(:[^=]*)?=(?!=)'
$ConstEnd  = [regex]';\s*(//.*)?$'
function Get-ConstSpans([string]$Path) {
  $lines = [System.IO.File]::ReadAllLines($Path)
  $out = New-Object System.Collections.Generic.List[string]
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $mm = $ConstRx.Match($lines[$i]); if (-not $mm.Success) { continue }
    $j = $i; while ($j -lt $lines.Count - 1 -and -not $ConstEnd.IsMatch($lines[$j])) { $j++ }
    # Identity = name + text, never the line number: an edit elsewhere in the file must not move the hash.
    $out.Add("$($mm.Groups[1].Value)`n" + (ConvertTo-PascalCodeOnly ($lines[$i..$j] -join "`n"))); $i = $j
  }
  ,$out
}
$notEmit      = @('UpsertCallEdge','WriteExternalStores','WriteRefHostBindings','PutProjectCopies','WriteClassRefArgs')   # WriteClassRefArgs (1.69 EXT169-PIN) = classref_args, written only by ResolveDispatch after the walk (resolver surface, resolver-surface.txt); PutProjectCopies (1.67 COND-EXT) = project_copies, written by the project-copy stage after the walk from a library comparison, never by the indexer's parse (its DDL is hashed through Storage.Schema); resolver surface (resolver-surface.txt); WriteExternalStores = schema_meta.external_stores, written by the resolve pass (R2, 2026-10-28); WriteRefHostBindings = ref_host_bindings, written after the calls pass from Resolver.HostBindings (INC2 B10, 1.51.1)
$HdrRx  = [regex]'^(?i)(function|procedure|constructor|destructor)\s+([A-Za-z0-9_]+\.)?([A-Za-z0-9_]+)'
$ImplRx = [regex]'^(?i)implementation\s*$'
function Get-TopLevelRoutines([string]$Path) {
  $lines = [System.IO.File]::ReadAllLines($Path)
  $out = New-Object System.Collections.Generic.List[object]
  $inImpl = $false
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if (-not $inImpl) { if ($ImplRx.IsMatch($lines[$i])) { $inImpl = $true }; continue }
    $mm = $HdrRx.Match($lines[$i])
    if ($mm.Success) { $out.Add([pscustomobject]@{ Line = $i; Name = $mm.Groups[3].Value }) }
  }
  for ($k = 0; $k -lt $out.Count; $k++) {
    $end = if ($k + 1 -lt $out.Count) { $out[$k+1].Line - 1 } else { $lines.Count - 1 }
    $out[$k] | Add-Member -NotePropertyName Text -NotePropertyValue ($lines[$out[$k].Line..$end] -join "`n")
  }
  ,$out
}
$storageRoutines = Get-TopLevelRoutines (Join-Path $repo $storagePas)
$emitSlices = @(); $emitMissing = @()
foreach ($n in ($emitRoutines | Sort-Object)) {
  $hit = @($storageRoutines | Where-Object { $_.Name -ieq $n })
  if ($hit.Count -eq 0) { $emitMissing += $n; continue }
  foreach ($h in $hit) { $emitSlices += "$storagePas::$n`n" + (ConvertTo-PascalCodeOnly $h.Text) }
}
Check 'every storage emit routine resolves to real source' ($emitMissing.Count -eq 0) `
  $(if ($emitMissing.Count) { $emitMissing -join ', ' } else { "$($emitRoutines.Count) found" })
$unlisted = @($storageRoutines | Where-Object { $_.Name -match '^(?i)(Upsert|Put|Insert|Write)' -and
  $emitRoutines -notcontains $_.Name -and $notEmit -notcontains $_.Name } | ForEach-Object { $_.Name })
Check 'no storage writer is outside the emit list' ($unlisted.Count -eq 0) `
  $(if ($unlisted.Count) { ($unlisted -join ', ') + '  -- add to $emitRoutines, or $notEmit with a reason' } else { 'emit list covers Upsert*/Put*/Insert*/Write*' })
$rel = @($files | ForEach-Object { $_.FullName.Substring($repo.Length + 1) } | Sort-Object)
Check 'the extraction surface is non-empty' ($rel.Count -gt 5) "$($rel.Count) file(s)"
Check 'the surface holds Storage.FileMembership.pas (StrsTrim decides stored TEXT)' `
  ($rel -contains 'src\storage\DRagLint.Storage.FileMembership.pas') 'missing from $files'
Check 'the surface holds Storage.Schema.pas (the DDL of every stored table)' `
  ($rel -contains 'src\storage\DRagLint.Storage.Schema.pas') 'missing from $files'
# Constant spans, sorted so moving a declaration within the file does not move the hash.
$constSpans = @((Get-ConstSpans (Join-Path $repo $storagePas)) | Sort-Object)
$constNames = @($constSpans | ForEach-Object { ($_ -split "`n", 2)[0] })
Check 'the column-list constants are hashed (*_COLS / *_PARAMS by declaration span)' `
  ($constNames -contains 'EXT_SE_COLS' -and $constNames -contains 'SYMBOL_FACTS_BASE_COLS') "$($constSpans.Count) constant(s)"
foreach ($c in $constSpans) { $emitSlices += "$storagePas::const::$c" }

$sha = [System.Security.Cryptography.SHA256]::Create()
$acc = New-Object System.IO.MemoryStream
foreach ($r in $rel) {
  $full  = Join-Path $repo $r
  $code  = if ($codeCache.ContainsKey($full)) { $codeCache[$full] } else { ConvertTo-PascalCodeOnly ([System.IO.File]::ReadAllText($full)) }
  $bytes = [System.Text.Encoding]::ASCII.GetBytes($code)   # X16: the CODE of the file, not its bytes
  $nameB = [System.Text.Encoding]::ASCII.GetBytes($r)   # path is part of the identity
  $acc.Write($nameB, 0, $nameB.Length)
  $acc.Write($bytes, 0, $bytes.Length)
}
foreach ($s in $emitSlices) {
  $sb = [System.Text.Encoding]::ASCII.GetBytes($s)
  $acc.Write($sb, 0, $sb.Length)
}
$acc.Position = 0
$hash = ([System.BitConverter]::ToString($sha.ComputeHash($acc)) -replace '-','').ToLower()
$acc.Dispose()

$current = "$version|$hash"

if (-not (Test-Path $baseline)) {
  Write-Host ''
  Write-Host 'no baseline yet -- create it with:' -ForegroundColor Yellow
  Write-Host "   $current"
  Write-Host "   -> $baseline"
  Check 'baseline exists' $false 'first run: write the line above into the baseline file'
} else {
  # EXACTLY ONE ACTIVE LINE, asserted before anything is compared.
  #
  # On 2026-08-26 the 1.9.0-alpha line was APPENDED rather than replacing the
  # 1.8.0-alpha one. This reads only the first, so it went on comparing against
  # a superseded version whose hash could never match again -- and because the
  # stored version could no longer equal the declared one, every run took the
  # "changed AND bumped" branch no matter what changed. The guard was
  # structurally incapable of failing for five days, over exactly the invariant
  # whose failure mode is silent: stale parses that answer confidently with
  # fewer results.
  #
  # Nothing detected it, because a permanently green guard produces no signal.
  # So the baseline's SHAPE is now part of what is checked.
  # A DEFER-UNTIL line is ACTIVE TOO, and must be separated out BEFORE counting.
  #
  # 2026-09-08: the 2026-08-31 repair above (c0e18b6, "the extractor version
  # guard could not fail") broke this guard a fourth way, in the opposite
  # direction from the first three. Those three made it incapable of FAILING;
  # this one made a whole documented mechanism incapable of being USED. A
  # DEFER-UNTIL line does not start with '#', so it counted as a second active
  # line and the hard `exit 1` below fired before the defer branch was ever
  # reached. Every deferral was therefore rejected as "an appended line silently
  # disarms this guard" -- advice that is exactly wrong for the one line the
  # baseline's own header instructs the reader to add.
  #
  # It went unnoticed because the last real deferral (2026-08-21) was discharged
  # ten days before the check was added, so nothing exercised the path. Found by
  # trying to USE it, not by reading it.
  #
  # The append hazard it exists to catch is untouched: two `<version>|<hash>`
  # lines still fail, and so do two DEFER-UNTIL lines.
  $activeAll = @(Get-Content $baseline | Where-Object { $_ -and -not $_.Trim().StartsWith('#') })
  $deferLines = @($activeAll | Where-Object { $_ -match '^\s*DEFER-UNTIL\|' })
  $active     = @($activeAll | Where-Object { $_ -notmatch '^\s*DEFER-UNTIL\|' })

  Check 'baseline carries exactly ONE active line' ($active.Count -eq 1) `
    "$($active.Count) found -- an appended line silently disarms this guard"
  if ($active.Count -ne 1) {
    Write-Host '   Keep ONE `<version>|<hash>` line; move superseded ones to `#` history.' -ForegroundColor Yellow
    Write-Host 'FAIL' -ForegroundColor Red; exit 1
  }
  Check 'baseline carries at most ONE DEFER-UNTIL line' ($deferLines.Count -le 1) `
    "$($deferLines.Count) found -- only the first is read, so a second is a silent no-op"
  if ($deferLines.Count -gt 1) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }

  $stored = $active[0].Trim()
  $sv, $sh = $stored -split '\|', 2

  if ($sh -eq $hash) {
    Check 'extraction surface unchanged' $true "version=$version"
  } elseif ($sv -ne $version) {
    Check 'extraction changed AND the version was bumped' $true "$sv -> $version"
    Write-Host ''
    Write-Host '   update the baseline to:' -ForegroundColor Yellow
    Write-Host "   $current"
  } else {
    # ---- DEFER-UNTIL: a dated, hash-pinned postponement --------------------
    # The owner sometimes needs an extractor fix TODAY without paying for the
    # full re-parse today (2026-08-19: constructors/destructors). Simply not
    # bumping is the failure this guard exists to prevent, so the postponement
    # is made explicit instead of silent:
    #
    #   DEFER-UNTIL|<yyyy-MM-dd>|<hash>|<reason>
    #
    # It is PINNED TO THIS EXACT HASH, so any further extractor change makes it
    # stop applying and the guard fails again immediately -- a deferral can
    # never come to cover a change nobody reviewed. And it EXPIRES on its own
    # date, so forgetting is not an option the mechanism allows.
    #
    # This is not a way to get green. It is louder than a bump, not quieter:
    # every run prints what is stale and when the debt falls due.
    $defer = Get-Content $baseline | Where-Object { $_ -match '^\s*DEFER-UNTIL\|' } | Select-Object -First 1
    $deferOk = $false
    if ($defer) {
      $parts = ($defer.Trim() -split '\|', 4)
      $dDate = $null
      $dHash = if ($parts.Count -ge 3) { $parts[2].Trim() } else { '' }
      $dWhy  = if ($parts.Count -ge 4) { $parts[3].Trim() } else { '(no reason given)' }
      # ParseExact in a try, not TryParseExact: the [ref] out-parameter overload
      # is a reliable way to lose an afternoon in PowerShell, and this needs no
      # speed.
      $parsed = $false
      try {
        $dDate  = [datetime]::ParseExact($parts[1].Trim(), 'yyyy-MM-dd',
                    [System.Globalization.CultureInfo]::InvariantCulture)
        $parsed = $true
      } catch { $parsed = $false }
      if (-not $parsed) {
        Check 'DEFER-UNTIL date is a valid yyyy-MM-dd' $false $parts[1]
      } elseif ($dHash -ne $hash) {
        Check 'DEFER-UNTIL covers the CURRENT extraction surface' $false `
              'the surface changed again since the deferral was recorded -- bump, or re-record it deliberately'
      } elseif ((Get-Date).Date -gt $dDate.Date) {
        Check "DEFER-UNTIL $($parts[1].Trim()) has EXPIRED" $false `
              "the bump is now overdue -- $dWhy"
      } else {
        $deferOk = $true
        Check "extraction changed; bump DEFERRED until $($parts[1].Trim())" $true $dWhy
        Write-Host ''
        Write-Host "   STALE ON PURPOSE: every existing index still holds the OLD parses." -ForegroundColor Yellow
        Write-Host "   Rebuild an index to pick up the change, or bump on $($parts[1].Trim())." -ForegroundColor Yellow
        Write-Host "   This runner goes RED by itself the day after that date." -ForegroundColor Yellow
      }
    }

    if (-not $deferOk) {
      Check 'extraction changed but DRAGLINT_EXTRACTOR_VERSION did NOT' $false `
            "still '$version' -- bump it, or every existing index keeps STALE parses silently"
      Write-Host ''
      Write-Host '   Bump DRAGLINT_EXTRACTOR_VERSION in src\core\DRagLint.Core.Model.pas,' -ForegroundColor Yellow
      Write-Host '   then re-run and update tests\extractor-version.baseline.' -ForegroundColor Yellow
      Write-Host '   If your change genuinely cannot affect extraction, say so in the' -ForegroundColor Yellow
      Write-Host '   baseline file and update the hash without bumping.' -ForegroundColor Yellow
      Write-Host '   To postpone a bump deliberately, add a dated DEFER-UNTIL line' -ForegroundColor Yellow
      Write-Host '   to the baseline -- see the comments there.' -ForegroundColor Yellow
    }
  }
}

# --- the product version must NOT be in the fingerprint ---------------------
$cli = Get-Content (Join-Path $repo 'src\cli\DRagLint.CLI.pas') -Raw
# the DEFINITION, not a forward declaration (LIBSPEED2 1.70 added one above it; the lazy match stopped in the next unit-level routine)
$fpBlock = [regex]::Match($cli, "function IndexerFingerprint\([^)]*\)\s*:\s*string;(?!\s*forward;).*?end;", 'Singleline').Value
Check 'the fingerprint uses the EXTRACTOR version' `
      ($fpBlock -match 'DRAGLINT_EXTRACTOR_VERSION') `
      'if this regresses to VERSION, every release re-parses everything again'
# F4 (deep review 2026-10-25): this used to be `-notmatch ... -or -match
# DRAGLINT_EXTRACTOR_VERSION`, i.e. implied by the check above, and its own
# pattern (\bVERSION\b) cannot match DRAGLINT_VERSION (underscore is a word
# char). A fingerprint embedding BOTH versions passed. It now asserts the
# absence of the product version on its own, and that the block was found.
# Comments are stripped first: the block's own explanatory { } comment names DRAGLINT_VERSION.
$fpCode = [regex]::Replace($fpBlock, '(?s)\{.*?\}|//[^\n]*', '')
Check 'the fingerprint block was found' ($fpBlock.Length -gt 0) 'IndexerFingerprint not located in DRagLint.CLI.pas'
Check 'the fingerprint does NOT use the product version' `
      ($fpBlock.Length -gt 0 -and $fpCode -notmatch '\bDRAGLINT_VERSION\b') `
      'a fingerprint carrying DRAGLINT_VERSION re-parses every index on every release'

if($fail){ Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
