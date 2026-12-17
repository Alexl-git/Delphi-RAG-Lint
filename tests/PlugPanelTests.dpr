program PlugPanelTests;
{$APPTYPE CONSOLE}
{ v156 PLUG: the plain cores of two IDE panel features.
    G-55 DragLint.Plugin.NewFindings -- the Structure panel's "new only" filter over a baseline the
         CLI wrote (`lint --write-baseline`); the filter IS TBaseline.Filter.
    G-54 DragLint.Plugin.LiveMetrics -- the routine row under the caret, from `metrics --json`.
  Usage: PlugPanelTests <fixture.pas> <baseline.json> <metrics.json> <rule id> <1-based line>
  The runner tests\autotest\run_v156_PLUG.ps1 indexes the fixture, writes the baseline and the
  metrics answer with the engine, and passes the first finding's rule and line.
  POSITIVE CONTROLS: the baselined finding must be DROPPED (a no-op filter keeps it) while a
  same-line finding of another rule is KEPT; without the baseline both are kept; the real
  metrics answer must name Classify with cyclomatic > 1 and Inner must win inside Outer. }
uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Model,
  DRagLint.Lint.Baseline,
  DragLint.Plugin.DiagnosticCache in '..\src\delphi-plugin\DragLint.Plugin.DiagnosticCache.pas',
  DragLint.Plugin.NewFindings in '..\src\delphi-plugin\DragLint.Plugin.NewFindings.pas',
  DragLint.Plugin.SymbolRow in '..\src\delphi-plugin\DragLint.Plugin.SymbolRow.pas',
  DragLint.Plugin.LiveMetrics in '..\src\delphi-plugin\DragLint.Plugin.LiveMetrics.pas';

var
  GPass, GFail: Integer;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  if ACond then
  begin
    Inc(GPass);
    Writeln('PASS  ', AName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL  ', AName);
    if ADetail <> '' then Writeln('      ', ADetail);
  end;
end;

function Diag(ALine0: Integer; const ACode: string): TDragLintDiagnostic;
begin
  Result:= Default(TDragLintDiagnostic);
  Result.Line:= ALine0;
  Result.Code:= ACode;
  Result.Message:= ACode;
end;

function Row(const AName: string; ALine, ALines, ACyc, ALoc: Integer): TRoutineMetric;
begin
  Result.Name:= AName;
  Result.Line:= ALine;
  Result.Lines:= ALines;
  Result.Cyclomatic:= ACyc;
  Result.BodyLoc:= ALoc;
end;

function IntsText(const AInts: TArray<Integer>): string;
begin
  Result:= '';
  for var I: Integer in AInts do Result:= Result + (if Result = '' then '' else ',') + IntToStr(I);
end;

procedure SymbolRowCases;
{ v158 SMALL item 4: lines a real engine printed for `query --name Classify` (1.57). The location is followed by
  `[impl a-b]` and `place=<p>`; the old reader took the LAST double-space field as the location. }
const
  Loc = 'C:\proj\src\PlugFix.pas';
var
  Row: TSymbolRow;
begin
  Check('row: place= after [impl]',
    ParseSymbolRow('function     Classify                       PlugFix.Classify (AValue: Integer): string  (' + Loc +
      ':5)  [impl 13-23] place=project', Row) and (Row.FilePath = Loc) and (Row.Line = 5),  // dl:ok magic-literal@ab30 -- REVIEWED 2026-11-29 NITS: test data (symbol-row fixture text offsets / line numbers, fixed timestamp parts), each literal stated by the fixture beside it
    Format('file=%s line=%d', [Row.FilePath, Row.Line]));
  Check('row: place= right after the location',
    ParseSymbolRow('class        TFoo                           Unit1.TFoo  (' + Loc + ':12) place=library', Row) and
    (Row.FilePath = Loc) and (Row.Line = 12), Format('file=%s line=%d', [Row.FilePath, Row.Line]));  // dl:ok magic-literal@b83f -- REVIEWED 2026-11-29 NITS: test data (symbol-row fixture text offsets / line numbers, fixed timestamp parts), each literal stated by the fixture beside it
  Check('row: forward at line suffix + place=',
    ParseSymbolRow('class        TBar                           Unit1.TBar  (' + Loc + ':30)  forward at line 3 place=project', Row) and
    (Row.FilePath = Loc) and (Row.Line = 30), Format('file=%s line=%d', [Row.FilePath, Row.Line]));  // dl:ok magic-literal@5ad9 -- REVIEWED 2026-11-29 NITS: test data (symbol-row fixture text offsets / line numbers, fixed timestamp parts), each literal stated by the fixture beside it
  Check('row: columns', ParseSymbolRow('function     Classify                       PlugFix.Classify (AValue: Integer): string  (' + Loc +
    ':5)  [impl 13-23] place=project', Row) and (Row.Kind = 'function') and (Row.QName = 'PlugFix.Classify'),
    Format('kind=%s qname=%s', [Row.Kind, Row.QName]));
  Check('row: header is not a row', not ParseSymbolRow('kind         name                           qualified_name', Row));
  Check('row: separator is not a row', not ParseSymbolRow(StringOfChar('-', 75), Row));  // dl:ok magic-literal@d3b0 -- REVIEWED 2026-11-29 NITS: test data (symbol-row fixture text offsets / line numbers, fixed timestamp parts), each literal stated by the fixture beside it
  Check('row: summary is not a row', not ParseSymbolRow('1 match(es)', Row));
  Check('row: note is not a row', not ParseSymbolRow('library: not configured', Row));
  { SYMSEARCH-EXACT (1.70): the box finds a symbol by PART of its name. >= 3 characters run the engine's
    `query --name-like` (substring, case-insensitive); shorter text stays the exact `--name`. }
  Check('query: 3+ chars use --name-like', Pos('--name-like "Total"', BuildSymbolQueryArgs('Total')) > 0);
  Check('query: 3+ chars carry a limit', Pos('--limit ', BuildSymbolQueryArgs('Total')) > 0);
  Check('query: text is trimmed', Pos('--name-like "Tot"', BuildSymbolQueryArgs('  Tot ')) > 0);
  Check('query: 2 chars stay exact --name', (Pos('--name "Id"', BuildSymbolQueryArgs('Id')) > 0) and
    (Pos('--name-like', BuildSymbolQueryArgs('Id')) = 0));
  Check('query: 1 char stays exact --name', Pos('--name "T"', BuildSymbolQueryArgs('T')) > 0);
  Check('query: empty text builds nothing', BuildSymbolQueryArgs('   ') = '');
  Check('rank: exact name is 0', SymbolMatchRank('PlugFix.TOrder.Total', 'total') = 0);
  Check('rank: prefix is 1', SymbolMatchRank('PlugFix.TOrder.TotalCost', 'TOTAL') = 1);
  Check('rank: substring is 2', SymbolMatchRank('PlugFix.TOrder.OrderTotal', 'total') = 2);
  Check('rank: no match is 3', SymbolMatchRank('PlugFix.TOrder.Other', 'total') = 3);
  var Rows: TArray<TSymbolRow>;
  SetLength(Rows, 4);
  Rows[0].QName:= 'U.OrderTotal';  Rows[1].QName:= 'U.TotalCost';
  Rows[2].QName:= 'U.Total';       Rows[3].QName:= 'U.AnotherTotal';
  SortSymbolRows(Rows, 'total');
  Check('sort: exact, prefix, then substring in engine order',
    (Rows[0].QName = 'U.Total') and (Rows[1].QName = 'U.TotalCost') and (Rows[2].QName = 'U.OrderTotal') and
    (Rows[3].QName = 'U.AnotherTotal'), Rows[0].QName + ' ' + Rows[1].QName + ' ' + Rows[2].QName + ' ' + Rows[3].QName);
end;

procedure CacheCases;
{ v158 SMALL item 3: the parsed baseline is cached by path + mtime. The proof is black-box: swap the file's CONTENT
  under an unchanged mtime and the old answer must stand (a cache); change the mtime and the new content must show. }
var
  Dir, Src, Base: string;
  Stamp         : TDateTime;
  Finding       : TLintFinding;
  R             : TNewFindingsResult;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'plugcache-' + TGUID.NewGuid.ToString.Substring(1, 8));  // dl:ok magic-literal@1357 -- REVIEWED 2026-11-29 REVFIX: test data (GUID slice for a unique scratch folder name)
  TDirectory.CreateDirectory(Dir);
  try
    Src:= TPath.Combine(Dir, 'c.pas');
    Base:= TPath.Combine(Dir, 'lint-baseline.json');
    TFile.WriteAllText(Src, 'line one' + sLineBreak + 'line two' + sLineBreak, TEncoding.UTF8);
    Finding:= Default(TLintFinding);
    Finding.RuleId:= 'r1';
    Finding.FilePath:= Src;
    Finding.StartLine:= 1;
    Finding.EndLine:= 1;
    TBaseline.Write(Base, [Finding]);
    Stamp:= EncodeDate(2026, 1, 2) + EncodeTime(3, 4, 5, 0);  // dl:ok magic-literal@6981 -- REVIEWED 2026-11-29 NITS: test data (symbol-row fixture text offsets / line numbers, fixed timestamp parts), each literal stated by the fixture beside it
    TFile.SetLastWriteTime(Base, Stamp);
    R:= FilterNewFindings(Base, Src, [Diag(0, 'r1')]);
    Check('cache: baselined row dropped', Length(R.Kept) = 0, Format('kept %d', [Length(R.Kept)]));
    TBaseline.Write(Base, []);
    TFile.SetLastWriteTime(Base, Stamp);
    R:= FilterNewFindings(Base, Src, [Diag(0, 'r1')]);
    Check('cache: same path + mtime serves the parsed baseline (no re-read)', Length(R.Kept) = 0,
      Format('kept %d', [Length(R.Kept)]));
    TFile.SetLastWriteTime(Base, Stamp + 1);
    R:= FilterNewFindings(Base, Src, [Diag(0, 'r1')]);
    Check('cache: a new mtime reloads the baseline', (Length(R.Kept) = 1) and (R.State = nfsApplied),
      Format('kept %d', [Length(R.Kept)]));
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

procedure BufferCases;
{ v159 NITS nit 7 (a): the 'new only' decision fingerprints the EDITOR BUFFER's line text, not the saved file. The baseline
  is written from the file as saved (line one / line two); the buffer is then edited without saving. }
var
  Dir, Src, Base: string;
  Finding       : TLintFinding;
  R             : TNewFindingsResult;
  Disk          : string;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'plugbuf-' + TGUID.NewGuid.ToString.Substring(1, 8));  // dl:ok magic-literal@2d31 -- REVIEWED 2026-11-29 NITS: test data (GUID slice for a unique scratch folder name)
  TDirectory.CreateDirectory(Dir);
  try
    Src:= TPath.Combine(Dir, 'b.pas');
    Base:= TPath.Combine(Dir, 'lint-baseline.json');
    Disk:= 'line one' + sLineBreak + 'line two' + sLineBreak;
    TFile.WriteAllText(Src, Disk, TEncoding.UTF8);
    Finding:= Default(TLintFinding);
    Finding.RuleId:= 'r1';
    Finding.FilePath:= Src;
    Finding.StartLine:= 1;
    Finding.EndLine:= 1;
    TBaseline.Write(Base, [Finding]);

    R:= FilterNewFindingsBuffer(Base, Src, Disk, [Diag(0, 'r1')]);
    Check('buffer: unedited buffer = saved text, the baselined row is dropped', (R.State = nfsApplied) and (Length(R.Kept) = 0),
      Format('kept %d', [Length(R.Kept)]));
    R:= FilterNewFindingsBuffer(Base, Src, 'line one EDITED' + #13#10 + 'line two' + #13#10, [Diag(0, 'r1')]);
    Check('buffer: an edited unsaved line reads as new although the file on disk is unchanged', Length(R.Kept) = 1,
      Format('kept %d', [Length(R.Kept)]));
    R:= FilterNewFindingsBuffer(Base, Src, 'line one EDITED' + #13#10 + 'line two' + #13#10, [Diag(0, 'r1'), Diag(1, 'r1')]);
    Check('buffer: only the edited line is new, the row 2 was never in the baseline, so it is new too', (Length(R.Kept) = 2),
      Format('kept %d', [Length(R.Kept)]));
    TFile.WriteAllText(Src, 'something else' + sLineBreak, TEncoding.UTF8);
    R:= FilterNewFindingsBuffer(Base, Src, '  line one  ' + #10 + 'line two', [Diag(0, 'r1')]);
    Check('buffer: the buffer wins over a changed file on disk; LF, indent and no final EOL are fine', Length(R.Kept) = 0,
      Format('kept %d', [Length(R.Kept)]));
    R:= FilterNewFindingsBuffer(Base, Src, '', [Diag(0, 'r1')]);
    Check('buffer: a row beyond the buffer reads as empty text and is new', Length(R.Kept) = 1);
    R:= FilterNewFindingsBuffer(TPath.Combine(Dir, 'nope.json'), Src, Disk, [Diag(0, 'r1')]);
    Check('buffer: no baseline file keeps every row', (R.State = nfsNoBaseline) and (Length(R.Kept) = 1));

    { parity with the CLI recipe: the same file text through both paths gives the same answer, ordinals included }
    TFile.WriteAllText(Src, 'dup' + sLineBreak + 'dup' + sLineBreak + 'dup' + sLineBreak, TEncoding.UTF8);
    Finding.StartLine:= 1;
    TBaseline.Write(Base, [Finding, Finding]);
    R:= FilterNewFindings(Base, Src, [Diag(0, 'r1'), Diag(1, 'r1'), Diag(2, 'r1')]);
    Check('parity: disk path drops the two baselined duplicates, keeps the third', (Length(R.Kept) = 1) and (R.Kept[0] = 2));
    R:= FilterNewFindingsBuffer(Base, Src, TFile.ReadAllText(Src, TEncoding.UTF8), [Diag(0, 'r1'), Diag(1, 'r1'), Diag(2, 'r1')]);
    Check('parity: buffer path gives the same answer as the disk path', (Length(R.Kept) = 1) and (R.Kept[0] = 2),
      Format('kept %d', [Length(R.Kept)]));
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

procedure PureCases;
var
  Rows: TArray<TRoutineMetric>;
  R   : TNewFindingsResult;
begin
  Check('path: setting wins', NewFindingsBaselinePath(' C:\b\x.json ', 'C:\p\a.dproj') = 'C:\b\x.json');
  Check('path: default under _D-RAG', SameText(NewFindingsBaselinePath('', 'C:\p\a.dproj'), 'C:\p\_D-RAG\lint-baseline.json'),
    NewFindingsBaselinePath('', 'C:\p\a.dproj'));
  Check('path: nothing known', NewFindingsBaselinePath('', '') = '');
  R:= FilterNewFindings('C:\no\such\baseline.json', 'C:\x.pas', [Diag(1, 'a'), Diag(2, 'b')]);
  Check('no baseline: state', R.State = nfsNoBaseline);
  Check('no baseline: all kept', (Length(R.Kept) = 2) and (R.Kept[0] = 0) and (R.Kept[1] = 1));
  Check('caption applied', NewFindingsCaption(2, 9, nfsApplied) = 'Diagnostics (2 new of 9)', NewFindingsCaption(2, 9, nfsApplied));
  Check('caption no baseline', NewFindingsCaption(9, 9, nfsNoBaseline) = 'Diagnostics (9, no baseline)');
  Check('keep rows: display order kept, dropped rows gone', IntsText(KeepRows([3, 0, 2, 1], [1, 3])) = '3,1',
    IntsText(KeepRows([3, 0, 2, 1], [1, 3])));
  Check('keep rows: nothing kept', Length(KeepRows([0, 1], [])) = 0);

  Rows:= [Row('U.Outer', 10, 21, 2, 18), Row('U.Outer.Inner', 15, 6, 2, 5), Row('U.Other', 40, 3, 1, 3)];
  Check('caret: inner wins', RoutineAtLine(Rows, 17) = 1);
  Check('caret: outer body', RoutineAtLine(Rows, 12) = 0);
  Check('caret: last body line', RoutineAtLine(Rows, 30) = 0);
  Check('caret: after outer', RoutineAtLine(Rows, 31) = -1);
  Check('caret: before any', RoutineAtLine(Rows, 1) = -1);
  Check('text', LiveMetricsText(Rows, 41) = 'U.Other: 3 lines, cyclomatic 1', LiveMetricsText(Rows, 41));
  Check('text: no routine', LiveMetricsText(Rows, 35) = '');
  Rows:= ParseRoutineMetrics('(loaded defaults from C:\x.json)' + sLineBreak +
    '{"schema":"x","routines":[{"name":"A.B","line":5,"lines":4,"cyclomatic":3,"body_loc":2}]}');
  Check('parse: stderr prefix skipped', (Length(Rows) = 1) and (Rows[0].Name = 'A.B') and (Rows[0].Line = 5) and
    (Rows[0].Lines = 4) and (Rows[0].Cyclomatic = 3) and (Rows[0].BodyLoc = 2));
  Check('parse: not JSON', Length(ParseRoutineMetrics('ERROR: metrics: no such index')) = 0);
  Rows:= ParseRoutineMetrics('(note {not the document})' + sLineBreak +
    '{"schema":"x","routines":[{"name":"C.D","line":9,"lines":2,"cyclomatic":1,"body_loc":1}]}');
  Check('parse: brace inside a stderr note skipped', (Length(Rows) = 1) and (Rows[0].Name = 'C.D'));
  CacheCases;
  BufferCases;
  SymbolRowCases;
  Check('cmd line', LiveMetricsCmdLine('e.exe', 'd.sqlite', 'C:\f.pas') =
    '"e.exe" metrics --db "d.sqlite" --level routine --in "C:\f.pas" --top 0 --json');
end;

procedure EngineCases(const AFixture, ABaseline, AMetrics, ARule: string; ALine: Integer);
var
  R   : TNewFindingsResult;
  Rows: TArray<TRoutineMetric>;
  At  : Integer;
begin
  R:= FilterNewFindings(ABaseline, AFixture, [Diag(ALine - 1, ARule), Diag(ALine - 1, 'zz-not-in-baseline')]);
  Check('engine baseline: applied', R.State = nfsApplied);
  Check('engine baseline: baselined finding dropped, other rule kept', (Length(R.Kept) = 1) and (R.Kept[0] = 1),
    Format('kept %d row(s)', [Length(R.Kept)]));
  R:= FilterNewFindings(ABaseline, AFixture, [Diag(ALine, ARule)]);
  Check('engine baseline: same rule on another line text is new', Length(R.Kept) = 1);

  Rows:= ParseRoutineMetrics(TFile.ReadAllText(AMetrics, TEncoding.UTF8));
  Check('engine metrics: routine rows read', Length(Rows) >= 3, Format('%d row(s)', [Length(Rows)]));
  At:= -1;
  for var I:= 0 to High(Rows) do
    if Rows[I].Name.EndsWith('Classify') then At:= I;
  Check('engine metrics: Classify has cyclomatic > 1', (At >= 0) and (Rows[At].Cyclomatic > 1));
  if At >= 0 then
    Check('engine metrics: caret in Classify body names it',
      LiveMetricsText(Rows, Rows[At].Line + 1).Contains('Classify'), LiveMetricsText(Rows, Rows[At].Line + 1));
  At:= -1;
  for var I:= 0 to High(Rows) do
    if Rows[I].Name.EndsWith('Inner') then At:= I;
  Check('engine metrics: caret in Inner picks Inner, not Outer',
    (At >= 0) and (RoutineAtLine(Rows, Rows[At].Line) = At));
end;

begin
  GPass:= 0;
  GFail:= 0;
  try
    PureCases;
    if ParamCount >= 5 then EngineCases(ParamStr(1), ParamStr(2), ParamStr(3), ParamStr(4), StrToInt(ParamStr(5)))
    else Check('engine inputs passed', False, 'usage: PlugPanelTests <fixture> <baseline> <metrics> <rule> <line>');
  except
    on E: Exception do Check('no exception', False, E.ClassName + ': ' + E.Message);
  end;
  Writeln(Format('%d passed, %d failed', [GPass, GFail]));
  if GFail > 0 then ExitCode:= 1;
end.
