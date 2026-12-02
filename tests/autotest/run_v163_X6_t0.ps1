<#
  run_v163_X6_t0.ps1 -- 1.63 EXT163-PREP: T0 of LOOKUP-SPEC rows X6-4 / X6-5 / X6-6 (CONTRACTS-163 C1).
    X6-4  (GREEN on 1.61 -> row DROPPED): Application.CreateForm(TClass, Var) in a .dpr gives call_literal_args
          rows lit_kind 'ident' (arg 0 = class, arg 1 = variable), order = call_line.
    X6-6  (GREEN on 1.61 -> row DROPPED): an empty literal '' is a lit_kind 'string' row with value ''.
    X6-5  (RED on 1.61): call_arg_counts(file_id, call_line, call_col, arg_count, has_parens) has one row per
          'call' ref, also when no argument is a literal: Open(sql) 1, Open(Q.Pick(sql)) 1 (+ Pick 1), Open 0/0,
          Open(AParam) 1, Open('x') 1, Open() 0/1.
          Negative: no row for a non-call ref (the 'member-access' twin). Positive control: the literal call
          Open('x') -- 1.61 already knows arg_count 1 from call_literal_args; the new table must agree.
  Run from a neutral CWD, pwsh 7.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x6t0'
try {
  Write-Host 'X6-4 CreateForm order (pin)'
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x64-dpr-createform') $work 'x64'
  V163-Check 'X6-4 index exit 0' ($i.Rc -eq 0) "rc=$($i.Rc)"
  $r = @(V163-Sql $Exe $i.Db "SELECT c.call_line AS ln, c.arg_index AS ai, c.lit_kind AS k, c.value AS v FROM call_literal_args c JOIN files f ON f.id = c.file_id WHERE c.callee_name = 'CreateForm' AND f.path LIKE '%.dpr' ORDER BY c.call_line, c.arg_index")
  $got = ($r | ForEach-Object { "$($_.v)/$($_.k)" }) -join ','
  V163-Check 'X6-4 three CreateForm calls, class + variable, in .dpr order' ($got -eq 'TMainForm64/ident,MainForm64/ident,TData64/ident,Data64/ident,TOther64/ident,Other64/ident') "got=$got"

  Write-Host 'X6-6 empty literal (pin)'
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x66-empty-literal') $work 'x66'
  $r = @(V163-Sql $Exe $i.Db "SELECT call_line AS ln, callee_name AS cn, arg_index AS ai, value AS v, lit_kind AS k FROM call_literal_args WHERE lit_kind = 'string' ORDER BY call_line, arg_index")
  $got = ($r | ForEach-Object { "$($_.cn)@$($_.ln)[$($_.ai)]='$($_.v)'" }) -join ','
  V163-Check "X6-6 Locate('') + Open('') + Open('nonempty')" ($got -eq "Locate@27[0]='',Open@28[0]='',Open@29[0]='nonempty'") "got=$got"

  Write-Host 'X6-5 argument count of every call (RED on 1.61)'
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x65-argcount') $work 'x65'
  $r = V163-Sql $Exe $i.Db ("SELECT a.call_line AS ln, a.call_col AS col, a.arg_count AS n, a.has_parens AS p, r.name_text AS nm " +
                            "FROM call_arg_counts a JOIN refs r ON r.file_id = a.file_id AND r.start_line = a.call_line AND r.start_col = a.call_col AND r.kind = 'call' " +
                            "WHERE a.call_line BETWEEN 30 AND 35 ORDER BY a.call_line, a.call_col")
  V163-Check 'X6-5 call_arg_counts table answers' $script:V163SqlOk 'query failed = table missing (1.61)'
  $got = (@($r) | ForEach-Object { "$($_.nm)@$($_.ln):$($_.n)/$($_.p)" }) -join ','
  V163-Check 'X6-5 counts per call' ($got -eq 'Open@30:1/1,Open@31:1/1,Pick@31:1/1,Open@32:0/0,Open@33:1/1,Open@34:1/1,Open@35:0/1') "got=$got"
  $orphan = V163-Sql $Exe $i.Db "SELECT COUNT(*) AS n FROM call_arg_counts a WHERE NOT EXISTS (SELECT 1 FROM refs r WHERE r.file_id = a.file_id AND r.start_line = a.call_line AND r.start_col = a.call_col AND r.kind = 'call')"
  V163-Check 'X6-5 negative: every row joins a call ref' (($null -ne $orphan) -and ([int]$orphan[0].n -eq 0)) "n=$(if ($orphan) { $orphan[0].n } else { 'query failed' })"
  $pc = V163-Sql $Exe $i.Db "SELECT c.arg_count AS lit, a.arg_count AS cnt FROM call_literal_args c JOIN call_arg_counts a ON a.file_id = c.file_id AND a.call_line = c.call_line AND a.call_col = c.call_col WHERE c.call_line = 34"
  V163-Check 'X6-5 positive control: agrees with call_literal_args.arg_count' (($null -ne $pc) -and (@($pc).Count -eq 1) -and ([int]$pc[0].lit -eq [int]$pc[0].cnt)) ''
  # REVFIX (REV-163b "not established"): AddArgCount keys its row on References.Last, so a call ref that is not
  # the LAST ref when it runs would lose its row. Every call ref of the fixture -- inherited (bare / with args),
  # nested Open(Pick(Format(.., [..]))), statement Self.Open2 -- must have one. 13 call refs (7 + 6) keep it non-vacuous.
  $cr = V163-Sql $Exe $i.Db ("SELECT COUNT(*) AS n, SUM(CASE WHEN EXISTS (SELECT 1 FROM call_arg_counts a WHERE a.file_id = r.file_id " +
                             "AND a.call_line = r.start_line AND a.call_col = r.start_col) THEN 0 ELSE 1 END) AS miss FROM refs r WHERE r.kind = 'call'")
  V163-Check 'X6-5 every call ref has its call_arg_counts row (call ref emitted last)' (($null -ne $cr) -and ([int]$cr[0].n -eq 13) -and ([int]$cr[0].miss -eq 0)) "calls=$(if ($cr) { $cr[0].n } else { 'query failed' }) missing=$(if ($cr) { $cr[0].miss } else { '' })"
}
finally { }
V163-Finish 'run_v163_X6_t0' $work -Keep:$KeepScratch
