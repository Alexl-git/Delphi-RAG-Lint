<#
  run_concat_in_loop_type_aware.ps1 -- with a STORE present, `concat-in-loop`
  must not report an accumulation whose target is PROVEN not to be a string.

  THE DEFECT (R11, plan 2026-09-24 D20-D31; measured 2026-09-27)
  --------------------------------------------------------------
  The rule is a tree-sitter query, so it cannot see a type. Two constraints
  make it type-safe WITHOUT a type (a numeric-literal operand, a `[`-opening
  array constructor -- see run_concat_in_loop_precision.ps1), but a VARIABLE
  operand is indistinguishable:

      Total := Total + Count;     -- Integer
      Sum   := Sum + D;           -- Double
      Inl   := Inl + D;           -- an INLINE var Inl: Double := 0
      Arr   := Arr + Other;       -- TArray<Integer>
      Result := Result + N;       -- a function returning Integer

  all fire, with advice ("use TStringList or string.Join") that is nonsense for
  them. On drag-lint's own source, lint-all reported 146, of which ~13 were
  such targets (Double x6, Integer x5, TArray x2).

  THE FIX, and what it deliberately does NOT do
  ---------------------------------------------
  When a store is present, each surface that merges the .scm findings -- `lint`,
  `lint-all` and the LSP -- drops a concat-in-loop finding whose target's
  declared type is PROVEN non-string (store category, or the intrinsic name
  heuristic for arrays/sets the store has no category for). A target whose type
  is UNKNOWN, or AMBIGUOUS (two routines declaring the name differently), is
  KEPT: the rule's recall on real string accumulation must not drop to buy
  precision. Without a store nothing changes (run_concat_in_loop_precision.ps1
  still pins the type-blind limitation there).

  Every "must NOT fire" case has a "MUST fire" twin in the same fixture, so a
  run that reports nothing -- or a rule that was switched off -- fails here.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-concat-typeaware-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir }
New-Item -ItemType Directory $WorkDir | Out-Null

# ---------- fixture: one project, one unit ----------
$unit = @(
  'unit ConcatTyped;'
  ''
  'interface'
  ''
  'type'
  '  TMystery = TUnresolvedElsewhere;'
  '  { the RTL declares a CLASS TArray (System.Generics.Collections): a project DB with a library resolves TArray<T> to tcClass (TAILS161) }'
  '  TArray = class'
  '  end;'
  '  TIntRows = TArray<Integer>;'
  '  THunk = record'
  '    From: Integer;'
  '    Lines: TArray<string>;'
  '  end;'
  ''
  'procedure Run(const AItems: TArray<string>; const AOther: TArray<Integer>; D: Double; Count: Integer);'
  'function SumInts(const AItems: TArray<Integer>): Integer;'
  'function JoinAll(const AItems: TArray<string>): string;'
  'procedure Ambig1;'
  'procedure Ambig2;'
  'function MakeRows(Count: Integer): TArray<Integer>;'
  'procedure FndLocal(const AOther: TArray<Integer>; Count: Integer);'
  'procedure FndVarParam(var Fnd: TArray<Integer>; Count: Integer);'
  'procedure FndOutParam(out Fnd: TArray<Integer>; Count: Integer);'
  'procedure FndString(const AItems: TArray<string>);'
  'function StrRowsResult(const AItems: TArray<string>): TArray<string>;'
  'procedure StrRowsLocal(const AItems: TArray<string>);'
  'function ComposeHunks(const pBefore: TArray<string>; const pHunks: TArray<THunk>): TArray<string>;'
  ''
  'implementation'
  ''
  'procedure Run(const AItems: TArray<string>; const AOther: TArray<Integer>; D: Double; Count: Integer);'
  'var'
  '  S: string;'
  '  Total: Integer;'
  '  Sum: Double;'
  '  Arr: TArray<Integer>;'
  '  M, Y: TMystery;'
  '  Item: string;'
  '  Lit: TArray<Integer>;'
  '  Al: TIntRows;'
  'begin'
  '  S := ''''; Total := 0; Sum := 0; Arr := nil;'
  '  for Item in AItems do'
  '  begin'
  '    S := S + Item;'
  '    Total := Total + Count;'
  '    Sum := Sum + D;'
  '    Arr := Arr + AOther;'
  '    M := M + Y;'
  '  end;'
  '  Lit := nil; Al := nil;'
  '  for Item in AItems do'
  '  begin'
  '    Lit := Lit + [Count];'
  '    Al := Al + AOther;'
  '  end;'
  '  var InlA: TArray<Integer> := [];'
  'for Count in AOther do'
  '    InlA := InlA + [Count];'
  '  var Inl: Double := 0;'
  '  var InlS: string := '''';'
  '  for Item in AItems do'
  '  begin'
  '    Inl := Inl + D;'
  '    InlS := InlS + Item;'
  '  end;'
  '  Writeln(S, Total, Sum, Length(Arr), Inl, InlS);'
  'end;'
  ''
  'function SumInts(const AItems: TArray<Integer>): Integer;'
  'var'
  '  N: Integer;'
  'begin'
  '  Result := 0;'
  '  for N in AItems do'
  '    Result := Result + N;'
  'end;'
  ''
  'function JoinAll(const AItems: TArray<string>): string;'
  'var'
  '  Piece: string;'
  'begin'
  '  Result := '''';'
  '  for Piece in AItems do'
  '    Result := Result + Piece;'
  'end;'
  ''
  'procedure Ambig1;'
  'var'
  '  Acc: string;'
  '  K: Integer;'
  '  W: string;'
  'begin'
  '  Acc := ''''; W := ''x'';'
  '  for K := 1 to 3 do'
  '    Acc := Acc + W;'
  '  Writeln(Acc);'
  'end;'
  ''
  'procedure Ambig2;'
  'var'
  '  Acc: Integer;'
  '  K: Integer;'
  'begin'
  '  Acc := 0;'
  '  for K := 1 to 3 do'
  '    Writeln(Acc);'
  'end;'
  ''
  'function MakeRows(Count: Integer): TArray<Integer>;'
  'begin'
  '  SetLength(Result, Count);'
  'end;'
  ''
  'procedure FndLocal(const AOther: TArray<Integer>; Count: Integer);'
  'var'
  '  Fnd: TArray<Integer>;'
  '  K: Integer;'
  'begin'
  '  Fnd := nil;'
  '  for K := 1 to 3 do'
  '    Fnd := Fnd + MakeRows(Count);'
  '  Writeln(Length(Fnd), Length(AOther));'
  'end;'
  ''
  'procedure FndVarParam(var Fnd: TArray<Integer>; Count: Integer);'
  'var'
  '  K: Integer;'
  'begin'
  '  for K := 1 to 3 do'
  '    Fnd := Fnd + MakeRows(Count);'
  'end;'
  ''
  'procedure FndOutParam(out Fnd: TArray<Integer>; Count: Integer);'
  'var'
  '  K: Integer;'
  'begin'
  '  Fnd := nil;'
  '  for K := 1 to 3 do'
  '    Fnd := Fnd + MakeRows(Count);'
  'end;'
  ''
  'procedure FndString(const AItems: TArray<string>);'
  'var'
  '  Fnd: string;'
  '  Item: string;'
  'begin'
  '  Fnd := '''';'
  '  for Item in AItems do'
  '    Fnd := Fnd + Item;'
  '  Writeln(Fnd);'
  'end;'
  ''
  'function StrRowsResult(const AItems: TArray<string>): TArray<string>;'
  'var'
  '  Item: string;'
  'begin'
  '  Result := nil;'
  '  for Item in AItems do'
  '  begin'
  '    Result := Result + [Item];'
  '    Result := Result + AItems;'
  '  end;'
  'end;'
  ''
  'procedure StrRowsLocal(const AItems: TArray<string>);'
  'var'
  '  Rows: TArray<string>;'
  '  Item: string;'
  'begin'
  '  Rows := nil;'
  '  for Item in AItems do'
  '    Rows := Rows + AItems;'
  '  Writeln(Length(Rows));'
  'end;'
  ''
  'function ComposeHunks(const pBefore: TArray<string>; const pHunks: TArray<THunk>): TArray<string>;'
  'var'
  '  VHunk: THunk;'
  '  VAt: Integer;'
  ''
  '  function Precedes(const pA, pB: THunk): Boolean;'
  '  begin'
  '    Result := pA.From < pB.From;'
  '  end;'
  ''
  'begin'
  '  Result := nil;'
  '  VAt := 0;'
  '  for VHunk in pHunks do'
  '  begin'
  '    while (VAt < VHunk.From) and (VAt < Length(pBefore)) do'
  '    begin'
  '      Result := Result + [pBefore[VAt]];'
  '      Inc(VAt);'
  '    end;'
  '    Result := Result + VHunk.Lines;'
  '  end;'
  'end;'
  ''
  'end.'
) -join "`r`n"
$pas = Join-Path $WorkDir 'ConcatTyped.pas'
[IO.File]::WriteAllText($pas, $unit + "`r`n", [Text.Encoding]::ASCII)
$dpr = @('program App;', '', 'uses', "  ConcatTyped in 'ConcatTyped.pas';", '', 'begin', 'end.') -join "`r`n"
$dprPath = Join-Path $WorkDir 'App.dpr'
[IO.File]::WriteAllText($dprPath, $dpr + "`r`n", [Text.Encoding]::ASCII)
$db = Join-Path $WorkDir 'App.sqlite'

$lines = [IO.File]::ReadAllLines($pas)
function LineOf([string]$Needle) {
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq $Needle) { return $i + 1 } }
  return -1
}
$fndArrLines = @(for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq 'Fnd := Fnd + MakeRows(Count);') { $i + 1 } })
Check 'three TArray Fnd statements located' ($fndArrLines.Count -eq 3)
$ln = [ordered]@{
  StringVar   = LineOf 'S := S + Item;'
  IntegerVar  = LineOf 'Total := Total + Count;'
  DoubleVar   = LineOf 'Sum := Sum + D;'
  ArrayVar    = LineOf 'Arr := Arr + AOther;'
  UnknownVar  = LineOf 'M := M + Y;'
  IntResult   = LineOf 'Result := Result + N;'
  StrResult   = LineOf 'Result := Result + Piece;'
  Ambiguous   = LineOf 'Acc := Acc + W;'
  InlineDbl   = LineOf 'Inl := Inl + D;'
  InlineStr   = LineOf 'InlS := InlS + Item;'
  ArrLiteral  = LineOf 'Lit := Lit + [Count];'
  AliasArr    = LineOf 'Al := Al + AOther;'
  FndString   = LineOf 'Fnd := Fnd + Item;'
  InlArrLit   = LineOf 'InlA := InlA + [Count];'
  StrArrApp   = LineOf 'Result := Result + [Item];'
  StrArrCat   = LineOf 'Result := Result + AItems;'
  StrArrLocal = LineOf 'Rows := Rows + AItems;'
  HunkApp     = LineOf 'Result := Result + [pBefore[VAt]];'
  HunkCat     = LineOf 'Result := Result + VHunk.Lines;'
}
Check 'all eighteen fixture statements located' (@($ln.Values) -notcontains -1) (($ln.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' ')

& { $ErrorActionPreference = 'Continue'; & $Exe index --project $dprPath --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'fixture indexed' ((Test-Path $db) -and $LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"

function FiredText([string[]]$Out) {
  $r = @()
  foreach ($line in $Out) { if ("$line" -match ':(\d+):\d+\s+\[\w+\]\s+concat-in-loop:') { $r += [int]$Matches[1] } }
  return ,@($r | Sort-Object -Unique)
}

# ---------- LSP driver (publishDiagnostics lines for concat-in-loop) ----------
function Frame($obj) {
  $j = $obj | ConvertTo-Json -Depth 20 -Compress
  return "Content-Length: $([Text.Encoding]::UTF8.GetByteCount($j))`r`n`r`n$j"
}
function FiredLsp([string]$PasFile, [string]$Db) {
  $uri  = 'file:///' + ($PasFile -replace '\\', '/')
  $text = [IO.File]::ReadAllText($PasFile)
  $msgs = @(
    (Frame @{ jsonrpc='2.0'; id=1; method='initialize'; params=@{ processId=$null; rootUri=$null; capabilities=@{} } })
    (Frame @{ jsonrpc='2.0'; method='initialized'; params=@{} })
    (Frame @{ jsonrpc='2.0'; method='textDocument/didOpen'; params=@{ textDocument=@{ uri=$uri; languageId='pascal'; version=1; text=$text } } })
    (Frame @{ jsonrpc='2.0'; id=99; method='shutdown'; params=@{} })
    (Frame @{ jsonrpc='2.0'; method='exit'; params=@{} })
  )
  $in = Join-Path $WorkDir 'lsp-in.txt'; $so = Join-Path $WorkDir 'lsp-out.txt'; $se = Join-Path $WorkDir 'lsp-err.txt'
  [IO.File]::WriteAllText($in, ($msgs -join ''), (New-Object Text.UTF8Encoding($false)))
  $null = Start-Process $Exe -ArgumentList @('lsp', '--db', "`"$Db`"") -WorkingDirectory $WorkDir `
            -RedirectStandardInput $in -RedirectStandardOutput $so -RedirectStandardError $se -NoNewWindow -Wait -PassThru; $null = $null.Handle
  $out = if (Test-Path $so) { [IO.File]::ReadAllText($so) } else { '' }
  $r = @()
  foreach ($body in ($out -split 'Content-Length: \d+\r\n\r\n')) {
    if ($body.Trim() -eq '') { continue }
    try { $m = $body | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($m.method -ne 'textDocument/publishDiagnostics') { continue }
    foreach ($d in @($m.params.diagnostics)) { if ($d.code -eq 'concat-in-loop') { $r += ([int]$d.range.start.line + 1) } }
  }
  return ,@($r | Sort-Object -Unique)
}

$surfaces = [ordered]@{
  'lint --db'     = FiredText @(& { $ErrorActionPreference = 'Continue'; & $Exe lint $pas --db $db 2>$null })
  'lint-all --db' = FiredText @(& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --rule concat-in-loop 2>$null })
  'lsp --db'      = FiredLsp $pas $db
}

foreach ($s in $surfaces.GetEnumerator()) {
  $fired = $s.Value
  Write-Host ''
  Write-Host ("{0}: fired on lines [{1}]" -f $s.Key, ($fired -join ', ')) -ForegroundColor Cyan
  Check "$($s.Key): string target S := S + Item MUST fire (positive control)"                 ($fired -contains $ln.StringVar)
  Check "$($s.Key): string Result := Result + Piece MUST fire (positive control, Result path)" ($fired -contains $ln.StrResult)
  Check "$($s.Key): UNKNOWN type M := M + Y MUST fire (recall kept)"                           ($fired -contains $ln.UnknownVar)
  Check "$($s.Key): AMBIGUOUS name Acc (string here, Integer elsewhere) MUST fire"             ($fired -contains $ln.Ambiguous)
  Check "$($s.Key): Integer Total := Total + Count must NOT fire"                              (-not ($fired -contains $ln.IntegerVar))
  Check "$($s.Key): Double Sum := Sum + D must NOT fire"                                       (-not ($fired -contains $ln.DoubleVar))
  Check "$($s.Key): TArray<Integer> Arr := Arr + AOther must NOT fire"                         (-not ($fired -contains $ln.ArrayVar))
  Check "$($s.Key): Integer function Result := Result + N must NOT fire"                       (-not ($fired -contains $ln.IntResult))
  Check "$($s.Key): INLINE string var InlS := InlS + Item MUST fire (positive control)"         ($fired -contains $ln.InlineStr)
  Check "$($s.Key): TArray literal append Lit := Lit + [Count] must NOT fire"  (-not ($fired -contains $ln.ArrLiteral))
  Check "$($s.Key): INLINE TArray InlA := InlA + [Count] must NOT fire"  (-not ($fired -contains $ln.InlArrLit))
  Check "$($s.Key): ALIAS-of-TArray Al := Al + AOther must NOT fire"  (-not ($fired -contains $ln.AliasArr))
  # Fnd is declared in four routines with different types: a file-wide map made it ambiguous
  # and the rule kept firing on the three TArray<Integer> ones (local, var param, out param).
  Check "$($s.Key): TArray local/var/out Fnd := Fnd + MakeRows(..) (name reused as string elsewhere) must NOT fire" `
    (@($fndArrLines | Where-Object { $fired -contains $_ }).Count -eq 0) ("lines=" + ($fndArrLines -join ','))
  Check "$($s.Key): string Fnd := Fnd + Item in the OTHER routine MUST fire (positive control)" ($fired -contains $ln.FndString)
  # TAILS161 (1.62): an array of STRING is not a string build (GRIDPROP dl:ok at GridPropDiff.Model.pas:199)
  Check "$($s.Key): TArray<string> function Result := Result + [Item] must NOT fire" (-not ($fired -contains $ln.StrArrApp))
  Check "$($s.Key): TArray<string> function Result := Result + AItems must NOT fire" (-not ($fired -contains $ln.StrArrCat))
  Check "$($s.Key): TArray<string> local Rows := Rows + AItems must NOT fire" (-not ($fired -contains $ln.StrArrLocal))
  Check "$($s.Key): TArray<string> function with a nested function: Result := Result + [pBefore[VAt]] must NOT fire" (-not ($fired -contains $ln.HunkApp))
  Check "$($s.Key): TArray<string> function with a nested function: Result := Result + VHunk.Lines must NOT fire" (-not ($fired -contains $ln.HunkCat))
  Check "$($s.Key): INLINE Double var Inl := Inl + D must NOT fire"                            (-not ($fired -contains $ln.InlineDbl))
}

Write-Host ''
Write-Host 'Without a store the .scm rule answers from the DECLARATION alone (drag-lint#7)' -ForegroundColor Cyan
$noStore = FiredText @(& { $ErrorActionPreference = 'Continue'; & $Exe lint $pas 2>$null })
Check 'lint (no --db): Integer Total := Total + Count (declared in the routine) no longer fires' (-not ($noStore -contains $ln.IntegerVar)) ("fired=[" + ($noStore -join ', ') + "]")

# ---------- INT-164 FIX-B: the SAME fixture with and without a store must agree ----------
# THE DEFECT (1.64 RG-A incidental 5): `Acc := Acc + One` with Acc: TArray<string> declared in the routine
# fired from bare `lint <file>` and was dropped by `lint --db` (DropNonStringConcat proves a container
# non-string; the store-less #not-declared-numeric? predicate knew only numeric types). The store answer
# is the right one: a dynamic array / set / TBytes / Variant target is never a string build. Every target
# below is declared in its own routine with ONE written type, so the store-less path can type it too.
Write-Host ''
Write-Host 'Parity: one fixture, lint with and without --db, equal concat-in-loop lines' -ForegroundColor Cyan
$parDir = Join-Path $WorkDir 'parity'
New-Item -ItemType Directory $parDir | Out-Null
$parUnit = @(
  'unit ConcatParity;'
  ''
  'interface'
  ''
  'function ArrLocal(const AItems: TArray<string>): TArray<string>;'
  'function ArrResult(const AItems: TArray<string>): TArray<string>;'
  'procedure ArrVarParam(var pAcc: TArray<string>; const AItems: TArray<string>);'
  'procedure OpenArrLocal(const AItems: TArray<string>);'
  'procedure BytesLocal(const AItems: TArray<string>; const AChunk: TBytes);'
  'procedure VariantLocal(const AItems: TArray<string>; const AV: Variant);'
  'function StrJoin(const AItems: TArray<string>): string;'
  ''
  'implementation'
  ''
  'function ArrLocal(const AItems: TArray<string>): TArray<string>;'
  'var'
  '  Acc: TArray<string>;'
  '  One: TArray<string>;'
  '  S: string;'
  'begin'
  '  Acc := nil;'
  '  for S in AItems do'
  '  begin'
  '    One := [S];'
  '    Acc := Acc + One;'
  '  end;'
  '  Result := Acc;'
  'end;'
  ''
  'function ArrResult(const AItems: TArray<string>): TArray<string>;'
  'var'
  '  K: Integer;'
  'begin'
  '  Result := nil;'
  '  for K := 0 to 2 do'
  '    Result := Result + AItems;'
  'end;'
  ''
  'procedure ArrVarParam(var pAcc: TArray<string>; const AItems: TArray<string>);'
  'var'
  '  K: Integer;'
  'begin'
  '  for K := 0 to 2 do'
  '    pAcc := pAcc + AItems;'
  'end;'
  ''
  'procedure OpenArrLocal(const AItems: TArray<string>);'
  'var'
  '  Rows: array of string;'
  '  K: Integer;'
  'begin'
  '  Rows := nil;'
  '  for K := 0 to 2 do'
  '    Rows := Rows + AItems;'
  '  Writeln(Length(Rows));'
  'end;'
  ''
  'procedure BytesLocal(const AItems: TArray<string>; const AChunk: TBytes);'
  'var'
  '  Buf: TBytes;'
  '  S: string;'
  'begin'
  '  Buf := nil;'
  '  for S in AItems do'
  '    Buf := Buf + AChunk;'
  '  Writeln(Length(Buf));'
  'end;'
  ''
  'procedure VariantLocal(const AItems: TArray<string>; const AV: Variant);'
  'var'
  '  V: Variant;'
  '  S: string;'
  'begin'
  '  V := 0;'
  '  for S in AItems do'
  '    V := V + AV;'
  '  Writeln(V);'
  'end;'
  ''
  'function StrJoin(const AItems: TArray<string>): string;'
  'var'
  '  S: string;'
  'begin'
  '  Result := '''';'
  '  for S in AItems do'
  '    Result := Result + S;'
  'end;'
  ''
  'end.'
) -join "`r`n"
$parPas = Join-Path $parDir 'ConcatParity.pas'
[IO.File]::WriteAllText($parPas, $parUnit + "`r`n", [Text.Encoding]::ASCII)
$parDpr = Join-Path $parDir 'Par.dpr'
[IO.File]::WriteAllText($parDpr, ((@('program Par;', '', 'uses', "  ConcatParity in 'ConcatParity.pas';", '', 'begin', 'end.') -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
$parDb = Join-Path $parDir 'Par.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index --project $parDpr --db $parDb 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'parity fixture indexed' ((Test-Path $parDb) -and $LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"
$parLines = [IO.File]::ReadAllLines($parPas)
$parJoin = -1
for ($i = 0; $i -lt $parLines.Count; $i++) { if ($parLines[$i].Trim() -eq 'Result := Result + S;') { $parJoin = $i + 1 } }
$parNo   = FiredText @(& { $ErrorActionPreference = 'Continue'; & $Exe lint $parPas --rule concat-in-loop 2>$null })
$parWith = FiredText @(& { $ErrorActionPreference = 'Continue'; & $Exe lint $parPas --rule concat-in-loop --db $parDb 2>$null })
Check 'parity: string Result := Result + S fires WITHOUT --db (positive control)' ($parNo -contains $parJoin) ("fired=[" + ($parNo -join ', ') + "]")
Check 'parity: string Result := Result + S fires WITH --db (positive control)' ($parWith -contains $parJoin) ("fired=[" + ($parWith -join ', ') + "]")
Check 'parity: lint with and without --db report the SAME concat-in-loop lines' (($parNo -join ',') -eq ($parWith -join ',')) ("no-db=[" + ($parNo -join ', ') + "] db=[" + ($parWith -join ', ') + "]")
Check 'parity: only the string accumulation fires (array / TBytes / Variant targets dropped on both paths)' (($parNo -join ',') -eq "$parJoin") ("no-db=[" + ($parNo -join ', ') + "]")

Write-Host ''
if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir -ErrorAction SilentlyContinue }
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
