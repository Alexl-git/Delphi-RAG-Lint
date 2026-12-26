unit DLT.V290pszero29.CyclesFixit;

/// <summary>The "Fix it" cell of the cycles chart (charts\src\Emit-Cycles.ps1): per cycle the exact dry-run command with the apply
/// command as its title, or "not available" with the reason, or "engine too old"; the verdict row, Anchored and Edges do not change.</summary>
/// <remarks>Twin of tests\autotest\run_charts_cycles_fixit.ps1: 24 checks = 24 tests, the same labels. The emitter stays PowerShell and is
/// the subject; the engine is the one under test, on copies of circular-demo and tests\fixtures\cyclefix\nocut, without a library.
/// Controls: a stub engine whose cycles have no fix object, and an Ask-Report run without a project. Category v290pszero29.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_charts_cycles_fixit.ps1 twin.</summary>
  [TestFixture]
  [Category('v290pszero29')]
  TDLPz29CyclesFixitTest = class
  strict private
    type
      { one page: the dot text and the numbers the emitter returns }
      TPage = record
        Dot: string;
        Cycles: string;
        Shown: string;
        Anchored: string;
        Edges: string;
        Error: string;
      end;
    var
      FRec: TC4Rec;
      FFx: TC4Fx;
      FDb: string;
      FProj: string;
      FDemo: TPage;
    function CopyAndIndex(const pRepoDir, pTag, pProject: string; out pProj: string): string;
    function BuildPage(const pDb, pProj, pEngine, pTag: string; const pSwitch: string = ''): TPage;
    function NewStub(const pTag: string; pCycles: TJSONArray): string;
    function AskDot(const pTag: string; const pMore: array of string; out pOut: string): string;
    procedure CheckDemo;
    procedure CheckNoCut;
    procedure CheckStubs;
    procedure CheckUnchanged;
    procedure CheckAskReport;
    procedure RunAll;
  public
    /// <summary>Indexes the two copies and builds every page once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">The runner's label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Pz29CyclesFixitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T2i1.Common,
  DLT.V290pszero29.Common;

const
  PWSH = 'pwsh.exe';
  LIVE_DB_ENV = 'DRAGLINT_CHARTS_ALLOW_LIVE_DB';
  ID_IDX_DEMO = 'demo: SANITY the copy indexed with 0 errors';
  ID_IDX_NOCUT = 'nocut: SANITY the copy indexed with 0 errors';
  ID_A0 = 'a0: SANITY three cycles drawn';
  ID_A1 = 'a1: `cycles --fix --project` once per AVAILABLE cycle (2 of 3 without the library)';
  ID_A2 = 'a2: the code cell names the cycle (--cycle 1, --cycle 3), the apply command is the TITLE';
  ID_A3 = 'a3: no draglint://copy href anywhere (nothing handles it) and no [copy] hint';
  ID_A4 = 'a4: cycle 3 names its chosen edge and `routine-call inversion`';
  ID_A5 = 'a5: cycle 1 names the Part B follow-up `move globals`';
  ID_A6 = 'a6: cycle 2 without the library reads `not available -- `';
  ID_B1 = 'b1: `not available -- construction`';
  ID_B2 = 'b2: no dry-run code cell for an unavailable fix';
  ID_C0 = 'c0: SANITY the real JSON has a fix object on all 3 cycles';
  ID_C1 = 'c1: every cycle reads `fix-it: engine too old`';
  ID_C2 = 'c2: no dry-run command and no `not available` cell rendered';
  ID_D1 = 'd1: cycle 2 reads `by member hand-over`';
  ID_D2 = 'd2: `cycles --fix --project` once per cycle (3 of 3)';
  ID_E1 = 'e1: Anchored / Edges as before the Fix it rows (9 anchored, 9 edges)';
  ID_E2 = 'e2: the verdict row text is unchanged';
  ID_E3 = 'e3: WITH -Playbook the engine Status wording is on the page (cycle 1 after the counted clause, cycles 2 and 3 verbatim)';
  ID_E4 = 'e4: WITHOUT -Playbook neither Status wording is on the page';
  ID_E5 = 'e5: -Playbook still renders the Fix it cells';
  ID_F1 = 'f1: SANITY the Ask-Report run produced a bundle with a dot';
  ID_F2 = 'f2: with -Project the Fix it commands name the real .dproj';
  ID_F3 = 'f3: CONTROL without -Project the page prints <your.dproj> (the check can fail)';
  STATUS_IMPL = 'legal in Delphi, low impact';   { the engine's Status of an implementation-only cycle; the chart's own verdict never says it }
  STATUS_INTF = '-- engine: interface coupling -- 3 of 4 uses between the units of this cycle are in INTERFACE uses clauses.';
  CYCLES = 3;
  WITHOUT_LIBRARY = 2;
  IMPL_ONLY_CYCLES = 2;
  SOURCE_EXTS: array[0..2] of string = ('.pas', '.dpr', '.dproj');

{ Fix it code cells (the monospace dry-run command), not counting the apply command in a TITLE. }
function CodeCells(const pDot: string): Integer;
begin
  Result:= TRegEx.Matches(pDot, 'FACE="[^"]+" POINT-SIZE="11">drag-lint cycles --fix --project ').Count;
end;

function CellDetail(const pDot: string): string;
begin
  Result:= 'count=' + IntToStr(CodeCells(pDot));
end;

{ The fix-it texts of a page, for a red check. }
function FixCells(const pDot: string): string;
begin
  var Cells: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(pDot, 'fix-it: [^<]*') do
    Cells:= Cells + [M.Value];
  Result:= string.Join(' | ', Cells);
end;

function TDLPz29CyclesFixitTest.CopyAndIndex(const pRepoDir, pTag, pProject: string; out pProj: string): string;
begin
  var Dir: string:= FFx.P(pTag);
  TDirectory.CreateDirectory(Dir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pRepoDir)) do
    for var Ext: string in SOURCE_EXTS do
      if SameText(TPath.GetExtension(F), Ext) then
        TFile.Copy(F, TPath.Combine(Dir, TPath.GetFileName(F)), True);
  pProj:= TPath.Combine(Dir, pProject);
  Result:= FFx.P(pTag + '.sqlite');
  var Text: string:= FFx.IndexProject(pProj, Result).Out;
  FRec.Add(pTag + ': SANITY the copy indexed with 0 errors', TPsSubject.Match(Text, ', 0 errors') and not TPsSubject.Match(Text, '[1-9]\d* errors'), Text);
end;

function TDLPz29CyclesFixitTest.BuildPage(const pDb, pProj, pEngine, pTag, pSwitch: string): TPage;
const
  AT_DOT = 0;
  AT_CYCLES = 1;
  AT_SHOWN = 2;
  AT_ANCHORED = 3;
  AT_EDGES = 4;
begin
  var Call: string:= '$r = & ' + TPsSubject.Quote(TDLPaths.Repo('charts\src\Emit-Cycles.ps1')) + ' -DbPath ' + TPsSubject.Quote(pDb) +
    ' -OutDir ' + TPsSubject.Quote(FFx.P('out-' + pTag)) + ' -Engine ' + TPsSubject.Quote(pEngine) + ' -Project ' + TPsSubject.Quote(pProj) +
    ' -LibraryDb none' + pSwitch + ' 6>$null; $r.Dot; $r.Cycles; $r.Shown; $r.Anchored; $r.Edges';
  var A: TPsAnswer:= TPsSubject.Ask(PWSH, FFx.Work, '', [Call])[0];
  Result:= Default(TPage);
  Result.Error:= A.Error;
  if TFile.Exists(A.Item(AT_DOT)) then
    Result.Dot:= TFile.ReadAllText(A.Item(AT_DOT), TEncoding.UTF8);
  Result.Cycles:= A.Item(AT_CYCLES);
  Result.Shown:= A.Item(AT_SHOWN);
  Result.Anchored:= A.Item(AT_ANCHORED);
  Result.Edges:= A.Item(AT_EDGES);
end;

{ An engine that answers `cycles` with the given JSON and hands every other verb to the engine under test. }
function TDLPz29CyclesFixitTest.NewStub(const pTag: string; pCycles: TJSONArray): string;
begin
  FFx.Put('stub-' + pTag + '\cycles.json', pCycles.ToJSON);
  FFx.Put('stub-' + pTag + '\stub.ps1', 'if ($args[0] -eq ''cycles'') { [IO.File]::ReadAllText((Join-Path $PSScriptRoot ''cycles.json'')); exit 0 }'#13#10'& ' +
    TPsSubject.Quote(TDLPaths.EngineExe) + ' @args'#13#10'exit $LASTEXITCODE'#13#10);
  Result:= FFx.P('stub-' + pTag + '\stub.ps1');
end;

procedure TDLPz29CyclesFixitTest.CheckDemo;
begin
  FDemo:= BuildPage(FDb, FProj, TDLPaths.EngineExe, 'demo');
  var T: string:= FDemo.Dot;
  FRec.Add(ID_A0, (FDemo.Cycles = IntToStr(CYCLES)) and (FDemo.Shown = IntToStr(CYCLES)), 'cycles=' + FDemo.Cycles + ' shown=' + FDemo.Shown + ' ' + FDemo.Error);
  FRec.Add(ID_A1, CodeCells(T) = WITHOUT_LIBRARY, CellDetail(T));
  FRec.Add(ID_A2, TPsSubject.Match(T, '>drag-lint cycles --fix --project [^<]*--cycle 1<') and TPsSubject.Match(T, '>drag-lint cycles --fix --project [^<]*--cycle 3<') and
    TPsSubject.Match(T, 'TITLE="drag-lint cycles --fix --project [^"]*--cycle 3 --apply"'), CellDetail(T));
  FRec.Add(ID_A3, (T <> '') and not TPsSubject.Match(T, 'draglint://copy') and not TPsSubject.Match(T, '\[copy\]'));
  FRec.Add(ID_A4, TPsSubject.Match(T, 'fix-it: demoblueprint -&gt; demoblueprint\.viewmodel by routine-call inversion'), FixCells(T));
  FRec.Add(ID_A5, TPsSubject.Match(T, 'fix-it: Part A first, then demoaudit -&gt; democonfig by move globals'), FixCells(T));
  { cycle 2 needs the platform library for its member hand-over; either refusal is the library-missing case }
  FRec.Add(ID_A6, TPsSubject.Match(T, 'fix-it: not available -- (receiver-unknown|cast-unseen: .*no index given declares)'), FixCells(T));
end;

procedure TDLPz29CyclesFixitTest.CheckNoCut;
begin
  var Proj: string;
  var Db: string:= CopyAndIndex('tests\fixtures\cyclefix\nocut', 'nocut', 'NoCut.dproj', Proj);
  var P: TPage:= BuildPage(Db, Proj, TDLPaths.EngineExe, 'nocut');
  FRec.Add(ID_B1, TPsSubject.Match(P.Dot, 'fix-it: not available -- construction'), FixCells(P.Dot) + ' ' + P.Error);
  FRec.Add(ID_B2, (P.Dot <> '') and (CodeCells(P.Dot) = 0), CellDetail(P.Dot));
end;

procedure TDLPz29CyclesFixitTest.CheckStubs;
const
  HAND_OVER = '{"available":true,"reason":"","edges":[{"from":"demogageport","to":"demouiconnect","recipe":"member-interface","chosen":true}]}';
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['cycles', '--db', FDb, '--project', FProj, '--format', 'json', '--edges', '--causes', '--library-db', 'none'], FFx.Work);
  var Parsed: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    var WithFix: Integer:= 0;
    if Parsed is TJSONArray then
      for var C: TJSONValue in TJSONArray(Parsed) do
        if (C is TJSONObject) and (TJSONObject(C).GetValue('fix') <> nil) then
          Inc(WithFix);
    FRec.Add(ID_C0, WithFix = CYCLES, R.Both);
    if WithFix <> CYCLES then
      Exit;   { the stubs are made from this answer }
    { the library case first: it needs the fix objects }
    var Second: TJSONObject:= TJSONArray(Parsed).Items[1] as TJSONObject;
    var Fix: TJSONObject:= Second.GetValue('fix') as TJSONObject;
    var Wanted: TJSONObject:= TJSONObject.ParseJSONValue(HAND_OVER) as TJSONObject;
    try
      for var Pair: TJSONPair in Wanted do
      begin
        Fix.RemovePair(Pair.JsonString.Value).Free;
        Fix.AddPair(Pair.JsonString.Value, Pair.JsonValue.Clone as TJSONValue);
      end;
    finally
      Wanted.Free;
    end;
    var StubMi: string:= NewStub('mi', TJSONArray(Parsed));
    for var C: TJSONValue in TJSONArray(Parsed) do
      TJSONObject(C).RemovePair('fix').Free;
    var StubOld: string:= NewStub('old', TJSONArray(Parsed));

    var Old: TPage:= BuildPage(FDb, FProj, StubOld, 'old');
    FRec.Add(ID_C1, TRegEx.Matches(Old.Dot, 'fix-it: engine too old').Count = CYCLES, FixCells(Old.Dot) + ' ' + Old.Error);
    FRec.Add(ID_C2, (Old.Dot <> '') and (CodeCells(Old.Dot) = 0) and not TPsSubject.Match(Old.Dot, 'fix-it: not available'), FixCells(Old.Dot));
    var Mi: TPage:= BuildPage(FDb, FProj, StubMi, 'mi');
    FRec.Add(ID_D1, TPsSubject.Match(Mi.Dot, 'fix-it: demogageport -&gt; demouiconnect by member hand-over'), FixCells(Mi.Dot) + ' ' + Mi.Error);
    FRec.Add(ID_D2, CodeCells(Mi.Dot) = CYCLES, CellDetail(Mi.Dot));
  finally
    Parsed.Free;
  end;
end;

procedure TDLPz29CyclesFixitTest.CheckUnchanged;
const
  ANCHORED = '9';
begin
  FRec.Add(ID_E1, (FDemo.Anchored = ANCHORED) and (FDemo.Edges = ANCHORED), 'anchored=' + FDemo.Anchored + ' edges=' + FDemo.Edges);
  FRec.Add(ID_E2, TPsSubject.Match(FDemo.Dot, '>interface coupling: \d+ of \d+ uses interface-section; every loop crosses an implementation use<') and
    TPsSubject.Match(FDemo.Dot, '>implementation-only<'));
  var P: TPage:= BuildPage(FDb, FProj, TDLPaths.EngineExe, 'playbook', ' -Playbook');
  FRec.Add(ID_E3, P.Dot.Contains(STATUS_INTF) and (C4Occ(P.Dot, STATUS_IMPL) = IMPL_ONLY_CYCLES), 'occurrences=' + IntToStr(C4Occ(P.Dot, STATUS_IMPL)) + ' ' + P.Error);
  FRec.Add(ID_E4, (FDemo.Dot <> '') and not FDemo.Dot.Contains(STATUS_IMPL) and not FDemo.Dot.Contains(STATUS_INTF));
  FRec.Add(ID_E5, CodeCells(P.Dot) = WITHOUT_LIBRARY, CellDetail(P.Dot));
end;

function TDLPz29CyclesFixitTest.AskDot(const pTag: string; const pMore: array of string; out pOut: string): string;
begin
  var A: TArray<string>:= ['-NoProfile', '-File', TDLPaths.Repo('charts\src\Ask-Report.ps1'), '-Question', 'cycles', '-Target', 'project', '-DbPath', FDb,
    '-Engine', FFx.P('wrap\wrap.ps1'), '-OutRoot', FFx.P('ask-' + pTag), '-Plain'];
  for var S: string in pMore do
    A:= A + [S];
  pOut:= TDLProcess.Run(PWSH, A, FFx.Work).Both;
  var M: TMatch:= TRegEx.Match(pOut.Replace(#13, ''), '^BUNDLE (.+?)\s*$', [roMultiLine]);
  Result:= if M.Success then TFile.ReadAllText(TPath.Combine(M.Groups[1].Value, 'graph.dot'), TEncoding.UTF8) else '';
end;

{ Ask-Report has no library parameter: the wrapper adds --library-db none, so no real library is opened. }
procedure TDLPz29CyclesFixitTest.CheckAskReport;
begin
  var Exe: string:= '& ' + TPsSubject.Quote(TDLPaths.EngineExe) + ' @args';
  FFx.Put('wrap\wrap.ps1', 'if ($args[0] -eq ''cycles'') { ' + Exe + ' --library-db none; exit $LASTEXITCODE }'#13#10 + Exe + #13#10'exit $LASTEXITCODE'#13#10);
  var Text: string;
  var Dot: string:= AskDot('proj', ['-Project', FProj], Text);
  FRec.Add(ID_F1, Dot <> '', Text);
  FRec.Add(ID_F2, Dot.Contains(FProj) and not TPsSubject.Match(Dot, '<your\.dproj>|&lt;your\.dproj&gt;'), FixCells(Dot));
  Dot:= AskDot('noproj', [], Text);
  FRec.Add(ID_F3, TPsSubject.Match(Dot, '&lt;your\.dproj&gt;|<your\.dproj>'), Text);
end;

procedure TDLPz29CyclesFixitTest.RunAll;
begin
  FDb:= CopyAndIndex('circular-demo', 'demo', 'CircularDemo.dproj', FProj);
  CheckDemo;
  CheckNoCut;
  CheckStubs;
  CheckUnchanged;
  CheckAskReport;
end;

procedure TDLPz29CyclesFixitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('pz29cycfix');
  var Saved: string:= GetEnvironmentVariable(LIVE_DB_ENV);
  try
    TT2i.SetEnv(LIVE_DB_ENV, '1');   { the scratch databases are not charts\scratch\db clones }
    RunAll;
  finally
    TT2i.SetEnv(LIVE_DB_ENV, Saved);
    FreeAndNil(FFx);
  end;
end;

procedure TDLPz29CyclesFixitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPz29CyclesFixitTest.Pz29CyclesFixitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Pz29CyclesFixitCheck', [ID_IDX_DEMO, ID_IDX_NOCUT, ID_A0, ID_A1, ID_A2, ID_A3, ID_A4, ID_A5, ID_A6, ID_B1, ID_B2, ID_C0, ID_C1, ID_C2,
    ID_D1, ID_D2, ID_E1, ID_E2, ID_E3, ID_E4, ID_E5, ID_F1, ID_F2, ID_F3]);
  TDUnitX.RegisterTestFixture(TDLPz29CyclesFixitTest);

end.
