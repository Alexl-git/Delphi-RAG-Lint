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
  Winapi.Windows,
  DRagLint.Core.Model,
  DRagLint.Lint.Baseline,
  DragLint.Plugin.DiagnosticCache in '..\src\delphi-plugin\DragLint.Plugin.DiagnosticCache.pas',
  DRagLint.Core.PageHint in '..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\src\core\DRagLint.Core.FormText.pas',
  DragLint.Plugin.NewFindings in '..\src\delphi-plugin\DragLint.Plugin.NewFindings.pas',
  DragLint.Plugin.SymbolRow in '..\src\delphi-plugin\DragLint.Plugin.SymbolRow.pas',
  DragLint.Plugin.LiveMetrics in '..\src\delphi-plugin\DragLint.Plugin.LiveMetrics.pas',
  DRagLint.Core.ControlChannel in '..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.JsonFile in '..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.OutputEncoding in '..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.ThreadJoin in '..\src\core\DRagLint.Core.ThreadJoin.pas',
  DragLint.Plugin.LogPaths in '..\src\delphi-plugin\DragLint.Plugin.LogPaths.pas',
  DragLint.Plugin.ProcRun in '..\src\delphi-plugin\DragLint.Plugin.ProcRun.pas',
  DragLint.Plugin.Telemetry in '..\src\delphi-plugin\DragLint.Plugin.Telemetry.pas',
  DRagLint.Core.StallJudge in '..\src\core\DRagLint.Core.StallJudge.pas',
  DRagLint.Core.JobObject in '..\src\core\DRagLint.Core.JobObject.pas',
  DRagLint.Core.ThreadEnd in '..\src\core\DRagLint.Core.ThreadEnd.pas';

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
  { SYMSEARCH-EXACT (1.70): the box finds a symbol by PART of its name; three positions. The SQL is checked in text here
    and run on the real engine below (EngineSymbolSql). }
  { SAFEDELETE-PREFILL (1.70): the qualified name of the one symbol the bare name resolves to. }
  Check('qname: one row -> its qualified name', ParseUniqueQName('note' + sLineBreak + '[{"qualified_name":"U.TFoo.Bar","name":"Bar"}]' + sLineBreak + 'library: x') = 'U.TFoo.Bar');
  Check('qname: forward + impl rows of ONE symbol -> that name', ParseUniqueQName('[{"qualified_name":"U.TFoo"},{"qualified_name":"U.TFoo"}]') = 'U.TFoo');
  Check('qname: two different symbols -> empty (ambiguous)', ParseUniqueQName('[{"qualified_name":"U.A.Bar"},{"qualified_name":"U.B.Bar"}]') = '');
  Check('qname: no row -> empty', ParseUniqueQName('[]') = '');
  Check('qname: not JSON -> empty', ParseUniqueQName('no match') = '');  { ALLOW-PREFILL (1.70): the rule of the finding on the caret line, from a lint --json answer. }
  Check('allow: rule of the finding on line 13', RuleAtLineFromLintJson('[{"rule":"empty-procedure-body","start_line":13},{"rule":"other","start_line":20}]', 13) = 'empty-procedure-body');
  Check('allow: second finding, line 20', RuleAtLineFromLintJson('[{"rule":"a","start_line":13},{"rule":"other","start_line":20}]', 20) = 'other');
  Check('allow: no finding on the line -> empty', RuleAtLineFromLintJson('[{"rule":"a","start_line":13}]', 14) = '');
  Check('allow: not JSON -> empty', RuleAtLineFromLintJson('nothing', 1) = '');  { 1.70 regression: the box searches every database the old query passed, project first, library last. }
  var Dbs: TArray<string>;
  Dbs:= SplitSearchDbs(' --db "C:\p\App.sqlite" --db "C:\x\library-Win64-D13.sqlite" --db "C:\p\Other.sqlite"');
  Check('dbs: all three kept', Length(Dbs) = 3);
  Check('dbs: project databases first in their order, library last',
    (Dbs[0] = 'C:\p\App.sqlite') and (Dbs[1] = 'C:\p\Other.sqlite') and (Dbs[2] = 'C:\x\library-Win64-D13.sqlite'));
  Check('dbs: no --db -> none', Length(SplitSearchDbs('')) = 0);
  Check('dbs: label is the file name without extension', SearchDbLabel('C:\p\App.sqlite') = 'App');  Check('sql: blank text builds nothing', BuildSymbolSql('  ', smmAnywhere) = '');
  Check('sql: anywhere pattern is %a%b%c%', Pos('LIKE ''%a%b%c%'' ESCAPE', BuildSymbolSql('ABC', smmAnywhere)) > 0);
  Check('sql: contains pattern is %abc%', Pos('LIKE ''%abc%'' ESCAPE', BuildSymbolSql('ABC', smmContains)) > 0);
  Check('sql: starts pattern is abc%', Pos('LIKE ''abc%'' ESCAPE', BuildSymbolSql('ABC', smmStarts)) > 0);
  Check('sql: one letter is always starts-with', Pos('LIKE ''a%'' ESCAPE', BuildSymbolSql('a', smmAnywhere)) > 0);
  Check('sql: _ and % in the text are escaped', Pos('LIKE ''%a!_b!%%'' ESCAPE', BuildSymbolSql('a_b%', smmContains)) > 0);
  Check('sql: single quotes in the text come out doubled (even count)', Odd(Length(BuildSymbolSql('a''b''''c', smmContains)) - Length(StringReplace(BuildSymbolSql('a''b''''c', smmContains), '''', '', [rfReplaceAll]))) = False);
  Check('sql: a backslash never precedes a quote it could escape on the command line', Pos('\''', BuildSymbolSql('a\', smmContains)) > 0);  Check('sql: no double quote survives', Pos('"', BuildSymbolSql('a"b', smmContains)) = 0);
  Check('sql: ranked before the limit', (Pos('END AS r', BuildSymbolSql('abc', smmAnywhere)) > 0) and
    (Pos('LIMIT 101', BuildSymbolSql('abc', smmAnywhere)) > Pos('ORDER BY', BuildSymbolSql('abc', smmAnywhere))));
  Check('sql: word-start glob for OT', Pos('GLOB ''*O*T*''', BuildSymbolSql('ot', smmAnywhere)) > 0);
  var SqlRows: TArray<TSymbolRow>;
  Check('sql json: rows parsed', ParseSymbolSqlRows('{"schema":"sql/1","rows":[["method","Total","P.T.Total","C:\\a\\P.pas",6]]}', SqlRows) and
    (Length(SqlRows) = 1) and (SqlRows[0].QName = 'P.T.Total') and (SqlRows[0].FilePath = 'C:\a\P.pas') and (SqlRows[0].Line = 6));
  Check('sql json: no rows is still an answer', ParseSymbolSqlRows('{"schema":"sql/1","rows":[]}', SqlRows) and (Length(SqlRows) = 0));
  Check('sql json: garbage is no answer', not ParseSymbolSqlRows('not json', SqlRows));end;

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
    { 2.9 LINTSPEED29-B: a source file saved as ANSI, with an umlaut, is no error }
    TFile.WriteAllBytes(Src, BytesOf('line ') + [$FC, 13, 10]);
    TBaseline.Write(Base, [Finding]);
    TFile.SetLastWriteTime(Base, Stamp + 2);
    R:= FilterNewFindings(Base, Src, [Diag(0, 'r1')]);
    Check('an ANSI source with an umlaut: baselined row dropped', (Length(R.Kept) = 0) and (R.State = nfsApplied),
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

function RunToText(const pCmd: string): string;
{ Runs one command line through cmd.exe with stdout in a temp file (TEMP of the caller) and returns the text. }
var
  SI : TStartupInfo;
  PI : TProcessInformation;
  Out: string;
  Cl : string;
begin
  Out:= TPath.Combine(TPath.GetTempPath, 'plugpanel-symsql.txt');
  Cl := 'cmd.exe /c "' + pCmd + ' > "' + Out + '" 2>&1"';
  FillChar(SI, SizeOf(SI), 0);
  SI.cb:= SizeOf(SI);
  Result:= '';
  if CreateProcess(nil, PChar(Cl), nil, nil, False, CREATE_NO_WINDOW, nil, nil, SI, PI) then
  begin
    WaitForSingleObject(PI.hProcess, 60000);  // dl:ok magic-literal -- REVIEWED 2026-12-17 NITS: test timeout in ms
    CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread);
    Result:= TFile.ReadAllText(Out);
    TFile.Delete(Out);
  end;
end;

{ The names the box would list for a typed text and mode, from the REAL engine, in list order. }
function SymbolNames(const pExe, pDb, pText: string; pMode: TSymbolMatchMode): string;
var
  Rows: TArray<TSymbolRow>;
  Json: string;
  I   : Integer;
begin
  Json:= RunToText(Format('"%s" sql --query "%s" --db "%s" --json', [pExe, BuildSymbolSql(pText, pMode), pDb]));
  Result:= '';
  if not ParseSymbolSqlRows(Json, Rows) then Exit('<no sql/1 answer: ' + Copy(Json, 1, 120) + '>');  // dl:ok magic-literal -- REVIEWED 2026-12-17 NITS: test diagnostic excerpt length
  for I:= 0 to High(Rows) do
    Result:= Result + (if I > 0 then ',' else '') + Copy(Rows[I].QName, LastDelimiter('.', Rows[I].QName) + 1, MaxInt);
end;

procedure SymbolSqlEngineCases(const pExe, pDb: string);
begin
  Check('engine: contains (ranked)', SymbolNames(pExe, pDb, 'od', smmContains) = 'Od,OddJob,CodeX', SymbolNames(pExe, pDb, 'od', smmContains));
  Check('engine: starts with', SymbolNames(pExe, pDb, 'od', smmStarts) = 'Od,OddJob', SymbolNames(pExe, pDb, 'od', smmStarts));
  Check('engine: anywhere in order, ranked exact/starts/contains/word starts/rest',
    SymbolNames(pExe, pDb, 'od', smmAnywhere) = 'Od,OddJob,CodeX,OrderDone,ObjectDefault,Oxd', SymbolNames(pExe, pDb, 'od', smmAnywhere));
  Check('engine: letters in the wrong order do not match', SymbolNames(pExe, pDb, 'lat', smmAnywhere) = '', SymbolNames(pExe, pDb, 'lat', smmAnywhere));
  Check('engine: _ in the text matches only a real underscore', SymbolNames(pExe, pDb, 'a_b', smmContains) = 'Xa_bY', SymbolNames(pExe, pDb, 'a_b', smmContains));
  Check('engine: _ in the text, anywhere mode, same', SymbolNames(pExe, pDb, 'a_b', smmAnywhere) = 'Xa_bY', SymbolNames(pExe, pDb, 'a_b', smmAnywhere));
  Check('engine: one letter is starts-with', SymbolNames(pExe, pDb, 'c', smmAnywhere) = 'CodeX', SymbolNames(pExe, pDb, 'c', smmAnywhere));
  Check('engine: the unit or path is not matched', SymbolNames(pExe, pDb, 'fx', smmContains) = '', SymbolNames(pExe, pDb, 'fx', smmContains));
  { typed text goes into SQL and a command line: none of these may break either; a statement that failed would give no sql/1 answer }
  Check('engine: single quote in the text', SymbolNames(pExe, pDb, 'o''d', smmContains) = '', SymbolNames(pExe, pDb, 'o''d', smmContains));
  Check('engine: double quote in the text', SymbolNames(pExe, pDb, 'o"d', smmContains) = 'Od,OddJob,CodeX', SymbolNames(pExe, pDb, 'o"d', smmContains));
  Check('engine: % matches only a real percent sign', SymbolNames(pExe, pDb, '%', smmContains) = '', SymbolNames(pExe, pDb, '%', smmContains));
  Check('engine: a lone _ is starts-with and matches no wildcard', SymbolNames(pExe, pDb, '_', smmContains) = '', SymbolNames(pExe, pDb, '_', smmContains));
  Check('engine: _b matches only a real underscore', SymbolNames(pExe, pDb, '_b', smmContains) = 'Xa_bY', SymbolNames(pExe, pDb, '_b', smmContains));
  Check('engine: backslash in the text', SymbolNames(pExe, pDb, '\', smmContains) = '', SymbolNames(pExe, pDb, '\', smmContains));
  Check('engine: backslash before a letter', SymbolNames(pExe, pDb, '\od', smmAnywhere) = '', SymbolNames(pExe, pDb, '\od', smmAnywhere));
  Check('engine: semicolon in the text', SymbolNames(pExe, pDb, ';', smmContains) = '', SymbolNames(pExe, pDb, ';', smmContains));
  Check('engine: ! (the escape character) in the text', SymbolNames(pExe, pDb, '!', smmContains) = '', SymbolNames(pExe, pDb, '!', smmContains));
  Check('engine: an injection attempt is only a name that matches nothing',
    SymbolNames(pExe, pDb, 'x''; DROP TABLE symbols; --', smmContains) = '', SymbolNames(pExe, pDb, 'x''; DROP TABLE symbols; --', smmContains));
  Check('engine: the index is intact after all of them', SymbolNames(pExe, pDb, 'od', smmContains) = 'Od,OddJob,CodeX');end;
procedure SourceGuardCases(const pPluginDir: string);
{ REPORTS-CLIPBOARD (1.70, owner 2026-12-17): no Reports command writes the clipboard by itself; only the Copy button of
  the report window does. A source guard, because the handler is VCL/IDE code the plain tests cannot run. }
var
  Src: string;
  A  : Integer;
  B  : Integer;
begin
  Src:= TFile.ReadAllText(TPath.Combine(pPluginDir, 'DragLint.Plugin.Reports.pas'));
  A:= Pos('procedure HandleReportDone', Src);
  B:= Pos('procedure StartReport', Src);
  Check('reports: HandleReportDone is found', (A > 0) and (B > A));
  Check('reports: HandleReportDone does not touch the clipboard', Pos('Clipboard', Copy(Src, A, B - A)) = 0);
  Check('reports: the window caption does not claim a copy', Pos('copied to the clipboard', Copy(Src, A, B - A)) = 0);
  Check('reports: the Copy button still copies', Pos('Clipboard.AsText:= FMemo.Lines.Text', Src) > 0);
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
    if (ParamCount >= 2) and (ParamStr(1) = '--srcguard') then SourceGuardCases(ParamStr(2));
    if (ParamCount >= 3) and (ParamStr(1) = '--symsql') then SymbolSqlEngineCases(ParamStr(2), ParamStr(3));
    if (ParamCount >= 1) and ((ParamStr(1) = '--symsql') or (ParamStr(1) = '--srcguard')) then // engine / source cases above
    else if ParamCount >= 5 then EngineCases(ParamStr(1), ParamStr(2), ParamStr(3), ParamStr(4), StrToInt(ParamStr(5)))
    else Check('engine inputs passed', False, 'usage: PlugPanelTests <fixture> <baseline> <metrics> <rule> <line>');
  except
    on E: Exception do Check('no exception', False, E.ClassName + ': ' + E.Message);
  end;
  Writeln(Format('%d passed, %d failed', [GPass, GFail]));
  if GFail > 0 then ExitCode:= 1;
end.
