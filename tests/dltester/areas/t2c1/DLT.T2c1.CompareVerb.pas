unit DLT.T2c1.CompareVerb;

/// <summary>`drag-lint compare` end to end against the REAL in-process engine: rerun of a saved report's command
/// (same / diff / json / html), usage errors, the stale-index refusal (exit 3), --update-doc rewriting one remarks
/// block, --show, CSV and graph bundle comparison, the hostile-SVG withholding with its CSP meta, entity and
/// quoted-id handling, unreadable charts, an exception inside the verb, --save / --auto snapshots, and --help.</summary>
/// <remarks>Twin of tests\autotest\run_compare_verb.ps1 (the runner's Checks are grouped into 29 tests, one per
/// C-* scenario; every Check keeps its own message and the same expectation). The scenario is stateful (edit
/// the fixture unit, reindex, edit again), so SetupFixture runs it once in order and records one named outcome
/// per Check. DRAGLINT_ASK_REPORT is pointed at a script that does not exist for the whole fixture (restored in
/// TearDownFixture), so a rerun that silently fell back to PowerShell could not pass. DRAGLINT_DOT is set from
/// DLT.DotExe for the whole fixture (restored in TearDownFixture): `ask` needs Graphviz, and without it every test
/// reports SKIP with DotSkipReason instead of failing. The fixture project is
/// tests\fixtures\compare-verb copied to scratch and indexed into a PRIVATE DB passed with --db on every rerun.
/// Category t2c1.</remarks>

interface

uses
  System.Generics.Collections,
  System.JSON,
  DLT.Engine,
  DUnitX.TestFramework;

type
  /// <summary>run_compare_verb.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@2f5d -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c1')]
  TDLT2cCompareVerbTest = class
  strict private
    FWork: string;
    FProj: string;
    FPasU: string;
    FTwoBlocks: string;
    FDb: string;
    FOld: string;
    FFix: string;
    FSavedAsk: string;
    FSavedDot: string;
    FSkip: string;  // non-empty: no Graphviz dot.exe on this machine, every test reports SKIP with this reason
    FOk: TDictionary<string, Boolean>;
    FWhy: TDictionary<string, string>;
    FJson: TObjectList<TJSONObject>;
    procedure Rec(const pName: string; pOk: Boolean; const pWhy: string = '');
    procedure Expect(const pNames: array of string);
    function Cmp(const pArgs: array of string): TDLRunResult;
    function J(const pText: string): TJSONObject;
    function JInt(pObj: TJSONObject; const pName: string): Integer;
    function ReadOrEmpty(const pPath: string): string;
    procedure EditUnit(const pName, pFrom, pTo: string);
    procedure UpdateIndex;
    procedure Phase1Same;
    procedure Phase2Diff;
    procedure Phase3Usage;
    procedure Phase4Stale;
    procedure Phase5Remarks;
    procedure Phase6ShowCsvGraph;
    procedure Phase7Hostile;
    procedure Phase8Bypasses;
    procedure Phase9EntityQuotedEmptyThrow;
    procedure Phase10SaveAuto;
    procedure Phase11UsageEnvelopes;
  public
    /// <summary>Runs the whole scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Setup: the fixture indexes into the temp DB and ask --plain writes the old report.</summary>
    [Test] procedure SetupIndexAndOldReport;
    /// <summary>C-SAME: same index, same answer: exit 0, "no differences", new run read the temp DB fresh.</summary>
    [Test] procedure CSame;
    /// <summary>C-DIFF: a new writer plus reindex: exit 1, the Reset row added, totals 2 to 3.</summary>
    [Test] procedure CDiff;
    /// <summary>C-JSON: --format json parses, schema compare/1, exit_code 1, counts 1 removed / 2 added.</summary>
    [Test] procedure CJson;
    /// <summary>C-HTML: --format html writes a file with light/dark css and prints its path.</summary>
    [Test] procedure CHtml;
    /// <summary>C-NOCMD: no source at all: exit 2 and usage on stderr.</summary>
    [Test] procedure CNoCmd;
    /// <summary>C-NOCMD2: a legacy old report without --command: exit 2 naming --command.</summary>
    [Test] procedure CNoCmd2;
    /// <summary>C-WARN: a legacy old report with --command: WARNING line first, the rerun answers.</summary>
    [Test] procedure CWarn;
    /// <summary>C-STALE: a member file edited and not reindexed: exit 3, ERROR on stderr, JSON envelope; reindexed answers again.</summary>
    [Test] procedure CStale;
    /// <summary>C-REMARKS: --in --line --update-doc rewrites only block 2; --update-doc needs --in.</summary>
    [Test] procedure CRemarks;
    /// <summary>C-SHOW: --show writes a page, exits 0, refuses other sources.</summary>
    [Test] procedure CShow;
    /// <summary>C-CSV: two forms CSVs compare as exit 1.</summary>
    [Test] procedure CCsv;
    /// <summary>C-GRAPH: two bundle folders compare as exit 1 with graph counts in the JSON.</summary>
    [Test] procedure CGraph;
    /// <summary>C-HOSTILE compare page: written, no script / handler / javascript: / payload, CSP meta, svg withheld.</summary>
    [Test] procedure CHostileComparePage;
    /// <summary>C-HOSTILE show page: written, no script / handler / javascript: / payload, CSP meta, svg withheld.</summary>
    [Test] procedure CHostileShowPage;
    /// <summary>C-HOSTILE split-script bypass: withheld on compare and show pages, text WARNING.</summary>
    [Test] procedure CHostileSplitScript;
    /// <summary>C-HOSTILE quote-onclick bypass: withheld on compare and show pages, text WARNING.</summary>
    [Test] procedure CHostileQuoteOnclick;
    /// <summary>C-HOSTILE colon-entity bypass: withheld on compare and show pages, text WARNING.</summary>
    [Test] procedure CHostileColonEntity;
    /// <summary>C-HOSTILE meta-refresh bypass: withheld on compare and show pages, text WARNING.</summary>
    [Test] procedure CHostileMetaRefresh;
    /// <summary>C-SAFE: the real graphviz svg is still inlined and marked, nothing withheld.</summary>
    [Test] procedure CSafe;
    /// <summary>C-ENTITY: a surrogate entity in a DOT title and the SVG never gives the stale exit 3 (json and html).</summary>
    [Test] procedure CEntity;
    /// <summary>C-QUOTED: quoted DOT ids are read, so two different charts are exit 1.</summary>
    [Test] procedure CQuoted;
    /// <summary>C-EMPTY: a non-blank DOT that parses to nothing is refused with exit 2 "parsed as empty".</summary>
    [Test] procedure CEmpty;
    /// <summary>C-THROW: an exception inside the verb (--output is a folder) gives exit 2, ERROR: class, JSON envelope.</summary>
    [Test] procedure CThrow;
    /// <summary>C-SAVE: --question --save writes an auto snapshot holding the real answer.</summary>
    [Test] procedure CSave;
    /// <summary>C-AUTO: --auto compares against the snapshot (no differences), then a real change gives exit 1.</summary>
    [Test] procedure CAuto;
    /// <summary>C-NOCMD / C-SHOW / C-USAGE JSON envelopes: exit 2 plus message, snapshot-only refusals.</summary>
    [Test] procedure CUsageEnvelopes;
    /// <summary>C-USAGE: --new without --old, --old-db without a command, --in without --line all exit 2.</summary>
    [Test] procedure CUsageFlags;
    /// <summary>C-HELP: compare --help exits 0 and the banner lists the verb.</summary>
    [Test] procedure CHelp;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.DotExe,
  DLT.Paths,
  DLT.WorkDir;

const
  TARGET = 'Unit1.TFoo.FName';
  DOT_ENV = 'DRAGLINT_DOT';
  WITHHELD = 'chart image withheld: the SVG contains content that is not allowed (';
  CSP_META = '<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; img-src data:; form-action ''none''; base-uri ''none''">';
  ASK_ENV = 'DRAGLINT_ASK_REPORT';
  EXIT_USAGE = 2;
  EXIT_STALE = 3;
  MIN_REMARKS_LINE = 6;

procedure TDLT2cCompareVerbTest.Rec(const pName: string; pOk: Boolean; const pWhy: string);
begin
  FOk.AddOrSetValue(pName, pOk);
  FWhy.AddOrSetValue(pName, pWhy);
end;

procedure TDLT2cCompareVerbTest.Expect(const pNames: array of string);
begin
  if FSkip <> '' then
  begin
    Assert.Pass('SKIP: ' + FSkip);
    Exit;
  end;
  for var N: string in pNames do
  begin
    var Ok: Boolean;
    var Why: string;
    Assert.IsTrue(FOk.TryGetValue(N, Ok) and FWhy.TryGetValue(N, Why), 'outcome recorded: ' + N);
    Assert.IsTrue(Ok, N + ' -- ' + Why);
  end;
end;

function TDLT2cCompareVerbTest.Cmp(const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, FWork);
end;

function TDLT2cCompareVerbTest.J(const pText: string): TJSONObject;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('{');
  if B < 0 then
    Exit;
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B)) as TJSONObject;
  if Result <> nil then
    FJson.Add(Result);
end;

function TDLT2cCompareVerbTest.JInt(pObj: TJSONObject; const pName: string): Integer;
begin
  Result:= -1;
  if pObj <> nil then
    pObj.TryGetValue<Integer>(pName, Result);
end;

function TDLT2cCompareVerbTest.ReadOrEmpty(const pPath: string): string;
begin
  Result:= '';
  if TFile.Exists(pPath) then
    Result:= TFile.ReadAllText(pPath);
end;

procedure TDLT2cCompareVerbTest.EditUnit(const pName, pFrom, pTo: string);
begin
  var T: string:= TFile.ReadAllText(FPasU);
  Rec(pName, T.Contains(pFrom), 'setup: Unit1.pas holds [' + pFrom + ']');
  TFile.WriteAllText(FPasU, T.Replace(pFrom, pTo), TEncoding.ASCII);
end;

procedure TDLT2cCompareVerbTest.UpdateIndex;
begin
  var R: TDLRunResult:= Cmp(['index', '--project', FProj, '--db', FDb]);
  Rec('setup-index', (R.ExitCode = 0) and TFile.Exists(FDb), Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
end;

procedure TDLT2cCompareVerbTest.SetupFixture;
begin
  FOk:= TDictionary<string, Boolean>.Create;
  FWhy:= TDictionary<string, string>.Create;
  FJson:= TObjectList<TJSONObject>.Create(True);
  FSavedAsk:= GetEnvironmentVariable(ASK_ENV);
  FSavedDot:= GetEnvironmentVariable(DOT_ENV);
  FWork:= TDLWorkDir.New('compareverb');
  var Dot: string:= DotExe;
  if Dot = '' then
  begin
    FSkip:= DotSkipReason;
    Exit;
  end;
  SetEnvironmentVariable(DOT_ENV, PChar(Dot));
  SetEnvironmentVariable(ASK_ENV, PChar(TPath.Combine(FWork, 'no-such-Ask-Report.ps1')));
  FFix:= TDLPaths.Repo('tests\charts\fixtures');
  var PDir: string:= TPath.Combine(FWork, 'proj');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\compare-verb'), PDir);
  FProj:= TPath.Combine(PDir, 'Cmp.dproj');
  FPasU:= TPath.Combine(PDir, 'Unit1.pas');
  FDb:= TPath.Combine(FWork, 'cmp.sqlite');
  FOld:= TPath.Combine(FWork, 'old.txt');
  UpdateIndex;
  var Ask: TDLRunResult:= Cmp(['ask', 'who-writes', '--target', TARGET, '--project', FProj, '--db', FDb, '--plain', '--out-root', TPath.Combine(FWork, 'bundles')]);
  Rec('setup-old', (Ask.ExitCode = 0) and TRegEx.IsMatch(Ask.StdOut, '(?m)^COMMAND who-writes '), Format('exit=%d err=%s', [Ask.ExitCode, Ask.StdErr]));
  TFile.WriteAllText(FOld, Ask.StdOut, TUTF8Encoding.Create(False));
  Phase1Same;
  Phase2Diff;
  Phase3Usage;
  Phase4Stale;
  Phase5Remarks;
  Phase6ShowCsvGraph;
  Phase7Hostile;
  Phase8Bypasses;
  Phase9EntityQuotedEmptyThrow;
  Phase10SaveAuto;
  Phase11UsageEnvelopes;
end;

procedure TDLT2cCompareVerbTest.TearDownFixture;
begin
  if FSavedAsk = '' then
    SetEnvironmentVariable(ASK_ENV, nil)
  else
    SetEnvironmentVariable(ASK_ENV, PChar(FSavedAsk));
  SetEnvironmentVariable(DOT_ENV, (if FSavedDot = '' then nil else PChar(FSavedDot)));
  FOk.Free;
  FWhy.Free;
  FJson.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cCompareVerbTest.Phase1Same;
begin
  var R: TDLRunResult:= Cmp(['compare', '--old', FOld, '--db', FDb]);
  Rec('same-exit', R.ExitCode = 0, Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  Rec('same-text', R.StdOut.Contains('result: no differences'), R.StdOut);
  Rec('same-fresh', TRegEx.IsMatch(R.StdOut, '(?m)^NEW .*index cmp\.sqlite .*\(fresh\)'), R.StdOut);
end;

procedure TDLT2cCompareVerbTest.Phase2Diff;
begin
  EditUnit('diff-edit', 'procedure TFoo.Reset;'#13#10'begin'#13#10, 'procedure TFoo.Reset;'#13#10'begin'#13#10'  FName:= '''';'#13#10);
  UpdateIndex;
  var R: TDLRunResult:= Cmp(['compare', '--old', FOld, '--db', FDb]);
  var Adds: TArray<string>:= nil;
  var Dels: TArray<string>:= nil;
  for var L: string in R.StdOut.Replace(#13, '').Split([#10]) do
    if L.StartsWith('+ ') then
      Adds:= Adds + [L]
    else if L.StartsWith('- ') then
      Dels:= Dels + [L];
  var AddsText: string:= string.Join('|', Adds);
  var DelsText: string:= string.Join('|', Dels);
  Rec('diff-exit', R.ExitCode = 1, Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  var ResetRows: Integer:= 0;
  for var A: string in Adds do
    if TRegEx.IsMatch(A, 'TFoo\.Reset @Unit1\.pas:\d+ -- 1 write site') then
      Inc(ResetRows);
  Rec('diff-reset-row', ResetRows = 1, AddsText);
  Rec('diff-totals', (Length(Adds) = 2) and (Length(Dels) = 1)
    and TRegEx.IsMatch(DelsText, '2 write sites / 2 routines') and TRegEx.IsMatch(AddsText, '3 write sites / 3 routines'), DelsText + '|' + AddsText);

  var RJ: TDLRunResult:= Cmp(['compare', '--old', FOld, '--db', FDb, '--format', 'json']);
  var O: TJSONObject:= J(RJ.StdOut);
  Rec('json-parses', O <> nil, RJ.StdOut);
  var Schema: string:= '';
  if O <> nil then
    O.TryGetValue<string>('schema', Schema);
  Rec('json-schema', Schema = 'compare/1', Schema);
  Rec('json-exit', (JInt(O, 'exit_code') = 1) and (RJ.ExitCode = 1), Format('exit=%d', [RJ.ExitCode]));
  var Counts: TJSONObject:= nil;
  if O <> nil then
    Counts:= O.GetValue('counts') as TJSONObject;
  Rec('json-counts', (JInt(Counts, 'removed') = 1) and (JInt(Counts, 'added') = 2), RJ.StdOut);

  var Html: string:= TPath.Combine(FWork, 'out.html');
  var RH: TDLRunResult:= Cmp(['compare', '--old', FOld, '--db', FDb, '--format', 'html', '--output', Html]);
  Rec('html-exit', RH.ExitCode = 1, Format('exit=%d err=%s', [RH.ExitCode, RH.StdErr]));
  Rec('html-file', TFile.Exists(Html), '');
  Rec('html-css', ReadOrEmpty(Html).Contains('prefers-color-scheme'), '');
  Rec('html-path', RH.StdOut.Contains(Html), RH.StdOut);
end;

procedure TDLT2cCompareVerbTest.Phase3Usage;
begin
  var R: TDLRunResult:= Cmp(['compare']);
  Rec('nocmd-exit', R.ExitCode = EXIT_USAGE, Format('exit=%d', [R.ExitCode]));
  Rec('nocmd-usage', R.StdErr.Contains('Usage: drag-lint compare'), R.StdErr);
  var Legacy: string:= TPath.Combine(FWork, 'legacy.txt');
  TDLWorkDir.WriteAsciiCrlf(Legacy, 'Who writes this field (drag-lint report who-writes) for Unit1.TFoo.Name, asked on 2026-10-01.'#10
    + 'Totals: 2 write sites / 2 routines.'#10'  Unit1.TFoo.SetName (Unit1.pas:10)'#10'  Unit1.TFoo.Load (Unit1.pas:42)'#10);
  R:= Cmp(['compare', '--old', Legacy]);
  Rec('nocmd2-exit', R.ExitCode = EXIT_USAGE, Format('exit=%d', [R.ExitCode]));
  Rec('nocmd2-names', R.StdErr.Contains('--command'), R.StdErr);
  R:= Cmp(['compare', '--old', Legacy, '--db', FDb, '--command', 'who-writes -Target ' + TARGET + ' -Project ' + FProj]);
  var OutLines: TArray<string>:= R.StdOut.Replace(#13, '').Split([#10]);
  var First: string:= (if Length(OutLines) > 0 then OutLines[0] else '');  // empty stdout: Split gives [], and [0] of it is a nil read
  Rec('warn-first', TRegEx.IsMatch(First, '^WARNING: .*original command is unknown'), Format('first=[%s] exit=%d err=%s', [First, R.ExitCode, R.StdErr]));
  Rec('warn-answer', (R.ExitCode = 0) or (R.ExitCode = 1), Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
end;

procedure TDLT2cCompareVerbTest.Phase4Stale;
begin
  EditUnit('stale-edit', '  FName:= '''';'#13#10, '  FName:= ''''; // edited, not reindexed'#13#10);
  var R: TDLRunResult:= Cmp(['compare', '--old', FOld, '--db', FDb]);
  Rec('stale-exit', R.ExitCode = EXIT_STALE, Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  Rec('stale-error', TRegEx.IsMatch(R.StdErr, '(?m)^ERROR: .*stale'), R.StdErr);
  R:= Cmp(['compare', '--old', FOld, '--db', FDb, '--format', 'json']);
  var O: TJSONObject:= J(R.StdOut);
  var Msg: string:= '';
  if O <> nil then
    O.TryGetValue<string>('message', Msg);
  Rec('stale-json', (R.ExitCode = EXIT_STALE) and (JInt(O, 'exit_code') = EXIT_STALE) and (Msg <> ''), Format('exit=%d out=%s', [R.ExitCode, R.StdOut]));
  UpdateIndex;
  Rec('stale-reindexed', Cmp(['compare', '--old', FOld, '--db', FDb]).ExitCode = 1, '');
end;

procedure TDLT2cCompareVerbTest.Phase5Remarks;
begin
  FTwoBlocks:= TPath.Combine(FWork, 'TwoBlocks.pas');
  var Tb: string:= TFile.ReadAllText(TPath.Combine(FFix, 'remarks\TwoBlocks.pas'));
  Tb:= Tb.Replace('COMMAND who-calls -Target "TFoo.Two" -Project "C:\P\A.dproj" -Depth 3', 'COMMAND who-writes -Target "' + TARGET + '" -Project "' + FProj + '"');
  TFile.WriteAllText(FTwoBlocks, Tb, TEncoding.ASCII);
  var Before: TArray<string>:= TFile.ReadAllLines(FTwoBlocks);
  var Line2: Integer:= 0;
  for var I: Integer:= 0 to High(Before) do
    if Before[I].Contains('COMMAND who-writes -Target "' + TARGET + '"') then
    begin
      Line2:= I + 1;
      Break;
    end;
  Rec('remarks-setup', Line2 > MIN_REMARKS_LINE, 'line2=' + IntToStr(Line2));
  var R: TDLRunResult:= Cmp(['compare', '--in', FTwoBlocks, '--line', IntToStr(Line2), '--db', FDb, '--update-doc']);
  var After: TArray<string>:= TFile.ReadAllLines(FTwoBlocks);
  Rec('remarks-exit', R.ExitCode = 1, Format('exit=%d err=%s out=%s', [R.ExitCode, R.StdErr, R.StdOut]));
  var Same: Boolean:= (Line2 > MIN_REMARKS_LINE) and (Length(After) >= Line2 - MIN_REMARKS_LINE + 1);
  if Same then
    for var I: Integer:= 0 to Line2 - MIN_REMARKS_LINE do
      if Before[I] <> After[I] then
        Same:= False;
  Rec('remarks-block1', Same, '');
  var AfterText: string:= string.Join(#10, After);
  Rec('remarks-block2', TRegEx.IsMatch(AfterText, 'TFoo\.SetName \(Unit1\.pas:\d+\)')
    and not TRegEx.IsMatch(AfterText, 'TFoo\.Bar \(Foo\.pas:10\)\s*\r?\n\s*/// </remarks>\s*\r?\n\s*procedure Two'), AfterText);
  Rec('remarks-usage', Cmp(['compare', '--old', FOld, '--update-doc']).ExitCode = EXIT_USAGE, '');
end;

procedure TDLT2cCompareVerbTest.Phase6ShowCsvGraph;
begin
  var Page: string:= TPath.Combine(FWork, 'show.html');
  var R: TDLRunResult:= Cmp(['compare', '--show', FOld, '--output', Page]);
  Rec('show-exit', R.ExitCode = 0, Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  Rec('show-page', ReadOrEmpty(Page).Contains('prefers-color-scheme'), '');
  Rec('show-refuses', Cmp(['compare', '--show', FOld, '--old', FOld]).ExitCode = EXIT_USAGE, '');

  R:= Cmp(['compare', '--old', TPath.Combine(FFix, 'forms\a.csv'), '--new', TPath.Combine(FFix, 'forms\b.csv')]);
  Rec('csv-exit', R.ExitCode = 1, Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));

  var Ga: string:= TPath.Combine(FWork, 'ga');
  var Gb: string:= TPath.Combine(FWork, 'gb');
  TDirectory.CreateDirectory(Ga);
  TDirectory.CreateDirectory(Gb);
  TFile.Copy(TPath.Combine(FFix, 'graph\who-writes-a.dot'), TPath.Combine(Ga, 'graph.dot'));
  TFile.Copy(TPath.Combine(FFix, 'graph\who-writes-a.svg'), TPath.Combine(Ga, 'graph.svg'));
  TFile.Copy(TPath.Combine(FFix, 'graph\who-writes-b.dot'), TPath.Combine(Gb, 'graph.dot'));
  TFile.Copy(TPath.Combine(FFix, 'graph\who-writes-a.svg'), TPath.Combine(Gb, 'graph.svg'));
  R:= Cmp(['compare', '--old', Ga, '--new', Gb, '--format', 'json']);
  var O: TJSONObject:= J(R.StdOut);
  Rec('graph-exit', R.ExitCode = 1, Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  var G: TJSONObject:= nil;
  if O <> nil then
    G:= O.GetValue('graph') as TJSONObject;
  Rec('graph-counts', (G <> nil) and (G.GetValue('nodes_added') <> nil), R.StdOut);
end;

procedure TDLT2cCompareVerbTest.Phase7Hostile;
begin
  var Ha: string:= TPath.Combine(FWork, 'ha');
  var Hb: string:= TPath.Combine(FWork, 'hb');
  TDirectory.CreateDirectory(Ha);
  TDirectory.CreateDirectory(Hb);
  TFile.Copy(TPath.Combine(FFix, 'graph\who-writes-a.dot'), TPath.Combine(Ha, 'graph.dot'));
  TFile.Copy(TPath.Combine(FFix, 'graph\hostile.svg'), TPath.Combine(Ha, 'graph.svg'));
  TFile.Copy(TPath.Combine(FFix, 'graph\who-writes-b.dot'), TPath.Combine(Hb, 'graph.dot'));
  TFile.Copy(TPath.Combine(FFix, 'graph\hostile.svg'), TPath.Combine(Hb, 'graph.svg'));
  var HPage: string:= TPath.Combine(FWork, 'hostile.html');
  var SPage: string:= TPath.Combine(FWork, 'hostile-show.html');
  var R: TDLRunResult:= Cmp(['compare', '--old', Ha, '--new', Hb, '--format', 'html', '--output', HPage]);
  var R2: TDLRunResult:= Cmp(['compare', '--show', Ha, '--output', SPage]);
  for var K: Integer:= 0 to 1 do
  begin
    var Tag: string:= if K = 0 then 'compare' else 'show';
    var Res: TDLRunResult:= if K = 0 then R else R2;
    var H: string:= ReadOrEmpty(if K = 0 then HPage else SPage);
    Rec('hostile-' + Tag + '-written', (Res.ExitCode <= 1) and (H <> ''), Format('exit=%d err=%s', [Res.ExitCode, Res.StdErr]));
    Rec('hostile-' + Tag + '-nopayload', (H <> '') and not TRegEx.IsMatch(H, '(?i)<script|<foreignobject|javascript:|alert\(|\son\w+\s*='),
      TRegEx.Match(H, '(?i).{0,60}(<script|javascript:|alert\(|\son\w+\s*=).{0,60}').Value);
    Rec('hostile-' + Tag + '-csp', H.Contains(CSP_META), '');
    Rec('hostile-' + Tag + '-withheld', not TRegEx.IsMatch(H, '(?i)<svg') and H.Contains(WITHHELD), TRegEx.Match(H, '(?i).{0,60}<svg.{0,60}').Value);
  end;
end;

procedure TDLT2cCompareVerbTest.Phase8Bypasses;
const
  SVG_HEAD = '<svg width="10pt" height="10pt" xmlns="http://www.w3.org/2000/svg"><g id="graph0" class="graph"><text>KEEP-NODE</text>';
var
  Names: array[0..3] of string;
  Payloads: array[0..3] of string;
begin
  Names[0]:= 'split-script';
  Payloads[0]:= '<scr<script>ipt>alert(11)</scr<script>ipt>';
  Names[1]:= 'quote-onclick';
  Payloads[1]:= '<text x="1"onclick="alert(12)">X</text>';
  Names[2]:= 'colon-entity';
  Payloads[2]:= '<a href="javascript&colon;alert(14)"><text>L</text></a>';
  Names[3]:= 'meta-refresh';
  Payloads[3]:= '<meta http-equiv="refresh" content="0;url=https://example.invalid/">';
  var Plain: string:= TPath.Combine(FWork, 'plain');
  TDirectory.CreateDirectory(Plain);
  TFile.Copy(TPath.Combine(FFix, 'graph\who-writes-a.dot'), TPath.Combine(Plain, 'graph.dot'));
  for var I: Integer:= 0 to High(Names) do
  begin
    var Bd: string:= TPath.Combine(FWork, 'byp-' + Names[I]);
    TDirectory.CreateDirectory(Bd);
    TFile.Copy(TPath.Combine(FFix, 'graph\who-writes-b.dot'), TPath.Combine(Bd, 'graph.dot'));
    TFile.WriteAllText(TPath.Combine(Bd, 'graph.svg'), SVG_HEAD + Payloads[I] + '</g></svg>', TEncoding.ASCII);
    var Bp: string:= TPath.Combine(FWork, 'byp-' + Names[I] + '.html');
    var Bs: string:= TPath.Combine(FWork, 'byp-' + Names[I] + '-show.html');  // dl:ok duplicate-code@a043 -- REVIEWED 2026-12-03 DTEST2c: the compare / show page loop mirrors the C-HOSTILE page loop of the runner; the two differ in their per-page expectations
    var Rb: TDLRunResult:= Cmp(['compare', '--old', Plain, '--new', Bd, '--format', 'html', '--output', Bp]);
    var Rs: TDLRunResult:= Cmp(['compare', '--show', Bd, '--output', Bs]);
    for var K: Integer:= 0 to 1 do
    begin
      var Tag: string:= if K = 0 then 'compare' else 'show';
      var Res: TDLRunResult:= if K = 0 then Rb else Rs;
      var H: string:= ReadOrEmpty(if K = 0 then Bp else Bs);
      Rec('byp-' + Names[I] + '-' + Tag, (Res.ExitCode <= 1) and (H <> '') and not TRegEx.IsMatch(H, '(?i)<svg|alert\(|example\.invalid')
        and H.Contains(WITHHELD) and H.Contains(CSP_META),
        Format('exit=%d err=%s hit=%s', [Res.ExitCode, Res.StdErr, TRegEx.Match(H, '(?i).{0,40}(<svg|alert\(|example\.invalid).{0,40}').Value]));
    end;
    var Rt: TDLRunResult:= Cmp(['compare', '--old', Plain, '--new', Bd]);
    Rec('byp-' + Names[I] + '-text', (Rt.ExitCode <= 1) and TRegEx.IsMatch(Rt.StdOut, '(?m)^WARNING: ' + TRegEx.Escape(WITHHELD)),
      Format('exit=%d out=%s', [Rt.ExitCode, Rt.StdOut]));
  end;
  var Safe: string:= TPath.Combine(FWork, 'safe.html');
  var Rf: TDLRunResult:= Cmp(['compare', '--old', TPath.Combine(FWork, 'gb'), '--new', TPath.Combine(FWork, 'ga'), '--format', 'html', '--output', Safe]);
  var H2: string:= ReadOrEmpty(Safe);
  Rec('safe', (Rf.ExitCode = 1) and H2.Contains('<svg') and H2.Contains('dl-added') and not H2.Contains('withheld'),
    Format('exit=%d err=%s', [Rf.ExitCode, Rf.StdErr]));
end;

procedure TDLT2cCompareVerbTest.Phase9EntityQuotedEmptyThrow;
begin
  var Ha: string:= TPath.Combine(FWork, 'ha');
  var Ea: string:= TPath.Combine(FWork, 'ea');
  TDirectory.CreateDirectory(Ea);
  var DotE: string:= TFile.ReadAllText(TPath.Combine(FFix, 'graph\who-writes-b.dot')).Replace('TITLE="6 write sites', 'TITLE="&#xD800; -- 6 write sites');
  TFile.WriteAllText(TPath.Combine(Ea, 'graph.dot'), DotE, TEncoding.ASCII);
  TFile.Copy(TPath.Combine(FFix, 'graph\hostile.svg'), TPath.Combine(Ea, 'graph.svg'));
  for var Fmt: string in ['json', 'html'] do
  begin
    var OutFile: string:= TPath.Combine(FWork, 'entity.' + Fmt);
    var R: TDLRunResult:= Cmp(['compare', '--old', Ha, '--new', Ea, '--format', Fmt, '--output', OutFile]);
    var Parsed: Boolean:= (Fmt = 'json') and TFile.Exists(OutFile) and (J(TFile.ReadAllText(OutFile)) <> nil);
    var Ok: Boolean:= (R.ExitCode <= 1) or ((R.ExitCode = EXIT_USAGE) and TRegEx.IsMatch(R.StdErr, '(?m)^ERROR: ') and ((Fmt <> 'json') or Parsed));
    Rec('entity-' + Fmt, Ok and (R.ExitCode <> EXIT_STALE), Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  end;

  var Qa: string:= TPath.Combine(FWork, 'qa.dot');
  var Qb: string:= TPath.Combine(FWork, 'qb.dot');
  TDLWorkDir.WriteAsciiCrlf(Qa, 'digraph G {'#10'  "A" -> "B";'#10'}'#10);
  TDLWorkDir.WriteAsciiCrlf(Qb, 'digraph G {'#10'  "A" -> "C";'#10'}'#10);
  var R2: TDLRunResult:= Cmp(['compare', '--old', Qa, '--new', Qb]);
  Rec('quoted', R2.ExitCode = 1, Format('exit=%d out=%s err=%s', [R2.ExitCode, R2.StdOut, R2.StdErr]));

  var Ma: string:= TPath.Combine(FWork, 'ma.dot');
  var Mb: string:= TPath.Combine(FWork, 'mb.dot');
  TDLWorkDir.WriteAsciiCrlf(Ma, 'graph G {'#10'  a -- b;'#10'}'#10);
  TDLWorkDir.WriteAsciiCrlf(Mb, 'graph G {'#10'  c -- d;'#10'}'#10);
  R2:= Cmp(['compare', '--old', Ma, '--new', Mb, '--format', 'json']);
  var O: TJSONObject:= J(R2.StdOut);
  Rec('empty', (R2.ExitCode = EXIT_USAGE) and R2.StdErr.Contains('parsed as empty') and (JInt(O, 'exit_code') = EXIT_USAGE),
    Format('exit=%d err=%s', [R2.ExitCode, R2.StdErr]));

  R2:= Cmp(['compare', '--old', TPath.Combine(FWork, 'ga'), '--new', TPath.Combine(FWork, 'gb'), '--format', 'json', '--output', FWork]);
  O:= J(R2.StdOut);
  Rec('throw', (R2.ExitCode = EXIT_USAGE) and TRegEx.IsMatch(R2.StdErr, '(?m)^ERROR: E\w+: ') and (JInt(O, 'exit_code') = EXIT_USAGE),
    Format('exit=%d err=%s out=%s', [R2.ExitCode, R2.StdErr, R2.StdOut]));
end;

procedure TDLT2cCompareVerbTest.Phase10SaveAuto;
begin
  var Snaps: string:= TPath.Combine(FWork, 'snaps');
  var R: TDLRunResult:= Cmp(['compare', '--question', 'who-writes', '--target', TARGET, '--project', FProj, '--db', FDb, '--save', '--auto', '--snapshot-dir', Snaps]);
  var Auto: TArray<string>:= nil;
  if TDirectory.Exists(TPath.Combine(Snaps, 'auto')) then
    Auto:= TDirectory.GetFiles(TPath.Combine(Snaps, 'auto'), '*.txt');
  Rec('save-exit', R.ExitCode = 0, Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  Rec('save-written', Length(Auto) = 1, R.StdOut);
  Rec('save-real', (Length(Auto) = 1) and TRegEx.IsMatch(TFile.ReadAllText(Auto[0]), 'TFoo\.Reset @Unit1\.pas'), '');
  R:= Cmp(['compare', '--auto', '--question', 'who-writes', '--target', TARGET, '--project', FProj, '--db', FDb, '--snapshot-dir', Snaps]);
  Rec('auto-same', (R.ExitCode = 0) and R.StdOut.Contains('no differences'), Format('exit=%d err=%s out=%s', [R.ExitCode, R.StdErr, R.StdOut]));
  EditUnit('auto-edit', '  FName:= ''''; // edited, not reindexed'#13#10, '');
  UpdateIndex;
  R:= Cmp(['compare', '--auto', '--question', 'who-writes', '--target', TARGET, '--project', FProj, '--db', FDb, '--snapshot-dir', Snaps]);
  Rec('auto-change', (R.ExitCode = 1) and TRegEx.IsMatch(R.StdOut, '(?m)^- .*TFoo\.Reset'), Format('exit=%d err=%s out=%s', [R.ExitCode, R.StdErr, R.StdOut]));
end;

procedure TDLT2cCompareVerbTest.Phase11UsageEnvelopes;
begin
  var Snaps: string:= TPath.Combine(FWork, 'snaps');
  var R: TDLRunResult:= Cmp(['compare', '--format', 'json']);
  var O: TJSONObject:= J(R.StdOut);
  var Schema: string:= '';
  var Msg: string:= '';
  if O <> nil then
  begin
    O.TryGetValue<string>('schema', Schema);
    O.TryGetValue<string>('message', Msg);
  end;
  Rec('env-nocmd', (R.ExitCode = EXIT_USAGE) and (Schema = 'compare/1') and (JInt(O, 'exit_code') = EXIT_USAGE) and (Msg <> ''),
    Format('exit=%d out=%s', [R.ExitCode, R.StdOut]));
  R:= Cmp(['compare', '--show', TPath.Combine(FWork, 'no-such-file.txt'), '--format', 'json']);
  O:= J(R.StdOut);
  Msg:= '';
  if O <> nil then
    O.TryGetValue<string>('message', Msg);
  Rec('env-show', (R.ExitCode = EXIT_USAGE) and (JInt(O, 'exit_code') = EXIT_USAGE) and (Msg <> ''), Format('exit=%d out=%s', [R.ExitCode, R.StdOut]));
  R:= Cmp(['compare', '--question', 'who-writes', '--format', 'json']);
  O:= J(R.StdOut);
  Rec('env-usage-target', (R.ExitCode = EXIT_USAGE) and (JInt(O, 'exit_code') = EXIT_USAGE), Format('exit=%d out=%s', [R.ExitCode, R.StdOut]));
  R:= Cmp(['compare', '--question', 'who-writes', '--target', 'T', '--save', '--update-doc', '--snapshot-dir', Snaps]);
  Rec('env-usage-updatedoc', (R.ExitCode = EXIT_USAGE) and R.StdErr.Contains('only takes a snapshot'), Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  R:= Cmp(['compare', '--question', 'who-writes', '--target', 'T', '--save', '--format', 'json', '--snapshot-dir', Snaps]);
  O:= J(R.StdOut);
  Rec('env-usage-json', (R.ExitCode = EXIT_USAGE) and (JInt(O, 'exit_code') = EXIT_USAGE), Format('exit=%d out=%s', [R.ExitCode, R.StdOut]));
  Rec('flag-new', Cmp(['compare', '--new', FOld]).ExitCode = EXIT_USAGE, '');
  Rec('flag-olddb', Cmp(['compare', '--old-db', FOld]).ExitCode = EXIT_USAGE, '');
  Rec('flag-in', Cmp(['compare', '--in', FTwoBlocks]).ExitCode = EXIT_USAGE, '');
  R:= Cmp(['compare', '--help']);
  Rec('help', (R.ExitCode = 0) and TRegEx.IsMatch(R.StdOut, '(?m)^  drag-lint compare '), Format('exit=%d', [R.ExitCode]));
end;

procedure TDLT2cCompareVerbTest.SetupIndexAndOldReport;
begin
  Expect(['setup-index', 'setup-old']);
end;

procedure TDLT2cCompareVerbTest.CSame;
begin
  Expect(['same-exit', 'same-text', 'same-fresh']);
end;

procedure TDLT2cCompareVerbTest.CDiff;
begin
  Expect(['diff-edit', 'diff-exit', 'diff-reset-row', 'diff-totals']);
end;

procedure TDLT2cCompareVerbTest.CJson;
begin
  Expect(['json-parses', 'json-schema', 'json-exit', 'json-counts']);
end;

procedure TDLT2cCompareVerbTest.CHtml;
begin
  Expect(['html-exit', 'html-file', 'html-css', 'html-path']);
end;

procedure TDLT2cCompareVerbTest.CNoCmd;
begin
  Expect(['nocmd-exit', 'nocmd-usage']);
end;

procedure TDLT2cCompareVerbTest.CNoCmd2;
begin
  Expect(['nocmd2-exit', 'nocmd2-names']);
end;

procedure TDLT2cCompareVerbTest.CWarn;
begin
  Expect(['warn-first', 'warn-answer']);
end;

procedure TDLT2cCompareVerbTest.CStale;
begin
  Expect(['stale-edit', 'stale-exit', 'stale-error', 'stale-json', 'stale-reindexed']);
end;

procedure TDLT2cCompareVerbTest.CRemarks;
begin
  Expect(['remarks-setup', 'remarks-exit', 'remarks-block1', 'remarks-block2', 'remarks-usage']);
end;

procedure TDLT2cCompareVerbTest.CShow;
begin
  Expect(['show-exit', 'show-page', 'show-refuses']);
end;

procedure TDLT2cCompareVerbTest.CCsv;
begin
  Expect(['csv-exit']);
end;

procedure TDLT2cCompareVerbTest.CGraph;
begin
  Expect(['graph-exit', 'graph-counts']);
end;

procedure TDLT2cCompareVerbTest.CHostileComparePage;
begin
  Expect(['hostile-compare-written', 'hostile-compare-nopayload', 'hostile-compare-csp', 'hostile-compare-withheld']);
end;

procedure TDLT2cCompareVerbTest.CHostileShowPage;
begin
  Expect(['hostile-show-written', 'hostile-show-nopayload', 'hostile-show-csp', 'hostile-show-withheld']);
end;

procedure TDLT2cCompareVerbTest.CHostileSplitScript;
begin
  Expect(['byp-split-script-compare', 'byp-split-script-show', 'byp-split-script-text']);
end;

procedure TDLT2cCompareVerbTest.CHostileQuoteOnclick;
begin
  Expect(['byp-quote-onclick-compare', 'byp-quote-onclick-show', 'byp-quote-onclick-text']);
end;

procedure TDLT2cCompareVerbTest.CHostileColonEntity;
begin
  Expect(['byp-colon-entity-compare', 'byp-colon-entity-show', 'byp-colon-entity-text']);
end;

procedure TDLT2cCompareVerbTest.CHostileMetaRefresh;
begin
  Expect(['byp-meta-refresh-compare', 'byp-meta-refresh-show', 'byp-meta-refresh-text']);
end;

procedure TDLT2cCompareVerbTest.CSafe;
begin
  Expect(['safe']);
end;

procedure TDLT2cCompareVerbTest.CEntity;
begin
  Expect(['entity-json', 'entity-html']);
end;

procedure TDLT2cCompareVerbTest.CQuoted;
begin
  Expect(['quoted']);
end;

procedure TDLT2cCompareVerbTest.CEmpty;
begin
  Expect(['empty']);
end;

procedure TDLT2cCompareVerbTest.CThrow;
begin
  Expect(['throw']);
end;

procedure TDLT2cCompareVerbTest.CSave;
begin
  Expect(['save-exit', 'save-written', 'save-real']);
end;

procedure TDLT2cCompareVerbTest.CAuto;
begin
  Expect(['auto-same', 'auto-edit', 'auto-change']);
end;

procedure TDLT2cCompareVerbTest.CUsageEnvelopes;
begin
  Expect(['env-nocmd', 'env-show', 'env-usage-target', 'env-usage-updatedoc', 'env-usage-json']);
end;

procedure TDLT2cCompareVerbTest.CUsageFlags;
begin
  Expect(['flag-new', 'flag-olddb', 'flag-in']);
end;

procedure TDLT2cCompareVerbTest.CHelp;
begin
  Expect(['help']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cCompareVerbTest);

end.
