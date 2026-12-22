unit DLT.T170ai.CyclefixPartAll;

/// <summary>Twin of run_cyclefix_part_all.ps1 (E18 Task 12): `cycles --fix --part all --apply` loops plan -> apply -> compile -> re-index until
/// the selected circular group is gone. (a) the demo, cycle 1: Part A then Part B, each compiled and verified; (b) / (c) the other two groups,
/// the last leaving no cycle; (d) the playbook scorer on a Part A apply; (e) `--part all` without `--apply` exits 2; (f) a failing iteration
/// (DRAGLINT_CYCLEFIX_BREAK=3) ends the loop, rolled back; (g) a refused group writes nothing; (h)-(k) the child protocol through the
/// DRAGLINT_CYCLEFIX_ALL_CHILD / _PLANT test seams (stale file never read, refused iteration kept, empty child is a failure, a no-op iteration
/// stops the loop and forwards the target flags).</summary>
/// <remarks>Check for check with the runner (39 checks). Demo = circular-demo copied to a TT4e6Fx scratch folder; the platform library is used
/// through a scratch COPY; `--apply` runs through TT4eDcc.GatedRun; the env seams are set in this process around the call only and removed
/// after. A SKIP of the runner (no rsvars.bat / no platform library DB) passes every test with its SKIP text. Category t170ai.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_part_all.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ai')]
  TDLT170aiCyclefixPartAllTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170aiCyclefixPartAllCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common,
  DLT.T170ai.Common;

type
  /// <summary>New-Demo's result.</summary>
  TPaProj = record
    Proj: string;
    Dproj: string;
    Db: string;
  end;

  /// <summary>Run-Fix's result: exit code, stdout, parsed JSON (owned by the script object).</summary>
  TPaFix = record
    Exit: Integer;
    Out: string;
    J: TJSONValue;
  end;

  /// <summary>The runner's script state.</summary>
  TPartAll = class
  strict private
    FFx: TT4e6Fx;
    FRec: TC4Rec;
    FLib: string;
    FJson: TObjectList<TJSONValue>;
    function NewDemo(const pTag: string): TPaProj;
    function RunFix(const pD: TPaProj; const pExtra: array of string; const pEnv: array of string; const pLibArg: string): TPaFix;
    function CyclesText(const pD: TPaProj): string;
    function TreeHash(const pDir: string): string;
    function RunStub(const pTag, pMode: string; const pExtra: array of string; out pLog: string): TPaFix;
  public
    /// <summary>Binds the scratch folder, the recorder and the library copy.</summary>
    constructor Create(pFx: TT4e6Fx; pRec: TC4Rec; const pLib: string);
    /// <summary>Frees the parsed JSON.</summary>
    destructor Destroy; override;
    /// <summary>Runs (a) to (k) in the runner's order.</summary>
    procedure Run;
  end;

const
  DEMO_REL = 'circular-demo';
  DPROJ = 'CircularDemo.dproj';
  C_NONE = 'none';
  BUILD_TIMEOUT = '1800';
  ENV_BREAK = 'DRAGLINT_CYCLEFIX_BREAK';
  ENV_CHILD = 'DRAGLINT_CYCLEFIX_ALL_CHILD';
  ENV_PLANT = 'DRAGLINT_CYCLEFIX_ALL_PLANT';
  C_MODE_REFUSED = 'refused';
  ID_SETUP = 'setup: demo indexed';
  ID_C_FINAL = 'c: final cycles prints "No circular unit dependencies found."';
  ID_I_EXIT = 'i: exit 1 (the child''s code)';
  ID_I_SYN = 'i: cycles[] holds a synthetic refused entry with the refusal';
  ID_TREE = ': tree byte-identical';

function Ids: TArray<string>;
begin
  Result:= [ID_SETUP, 'a: exit 0', 'a: document is cycle-fix/1, mode apply, part all', 'a: cycles[] has 2 iterations', 'a: iterations = 2',
    'a: iteration 1 is Part A', 'a: iteration 2 is Part B', 'a: Part B cuts demoaudit->democonfig',
    'a: every iteration wrote files, compiled ok and verified', 'a: ok = true, exit_code 0',
    'a: cycles on the re-indexed DB: group 1 gone, 2 groups left', 'b: exit 0, 1 iteration, verified', 'c: exit 0, 1 iteration, verified', ID_C_FINAL,
    'd: setup: the Part A apply (one iteration) exit 0', 'd: iteration 1 of (a) wrote the same files as the single Part A apply', 'd: SCORE: PASS 4/4',
    'e: exit 2', 'e: names --apply and the stale line numbers', 'e: nothing written', 'f: exit 1',
    'f: cycles[] holds the failing iteration only, rolled back', 'f: refusal compile-error', 'f: stopped says iteration 1 ended', 'f' + ID_TREE,
    'g: exit 1', 'g: cycles[0] verdict refused, nothing written', 'g' + ID_TREE, 'h: exit 2, not the planted success',
    'h: no iteration was recorded from the stale file', 'h: error says the loop could not continue', 'h' + ID_TREE, ID_I_EXIT, ID_I_SYN, 'j: exit 2',
    'j: error names the empty child', 'k: exit 1', 'k: stopped = no edge is cuttable, after 1 iteration', 'k: the child got both --library-db and --rules-dir'];
end;

constructor TPartAll.Create(pFx: TT4e6Fx; pRec: TC4Rec; const pLib: string);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FLib:= pLib;
  FJson:= TObjectList<TJSONValue>.Create(True);
end;

destructor TPartAll.Destroy;
begin
  FJson.Free;
  inherited Destroy;
end;

function TPartAll.NewDemo(const pTag: string): TPaProj;
begin
  Result.Proj:= FFx.P(pTag + '-proj');
  TT170ai.CopyFixture(DEMO_REL, Result.Proj);
  Result.Dproj:= TPath.Combine(Result.Proj, DPROJ);
  Result.Db:= FFx.P(pTag + '.sqlite');
  FFx.Run(['index', '--project', Result.Dproj, '--db', Result.Db]);
end;

function TPartAll.RunFix(const pD: TPaProj; const pExtra: array of string; const pEnv: array of string; const pLibArg: string): TPaFix;
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', BUILD_TIMEOUT, '--project', pD.Dproj, '--db', pD.Db, '--library-db', pLibArg];
  for var E: string in pExtra do
    A:= A + [E];
  A:= A + ['--format', 'json'];
  var I: Integer:= 0;
  while I < Length(pEnv) do
  begin
    SetEnvironmentVariable(PChar(pEnv[I]), PChar(pEnv[I + 1]));
    Inc(I, 2);
  end;
  try
    var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, FFx.Work);
    Result.Exit:= R.ExitCode;
    Result.Out:= R.StdOut;
  finally
    I:= 0;
    while I < Length(pEnv) do
    begin
      SetEnvironmentVariable(PChar(pEnv[I]), nil);
      Inc(I, 2);
    end;
  end;
  Result.J:= TJSONValue.ParseJSONValue(Result.Out.Trim);
  if Result.J <> nil then
    FJson.Add(Result.J);
end;

function TPartAll.CyclesText(const pD: TPaProj): string;
begin
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(['cycles', '--db', pD.Db]).Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function TPartAll.TreeHash(const pDir: string): string;  // dl:ok method-could-be-static@8c30 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
begin
  Result:= '';
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files);
  for var F: string in Files do
    if not TRegEx.IsMatch(F, '\\(Win32|Win64|__history|__recovery)\\', [roIgnoreCase])
      and not TRegEx.IsMatch(TPath.GetExtension(F), '^\.(dcu|exe|res|identcache|local|stat|dsk|map|rsm|drc)$', [roIgnoreCase]) then
      Result:= Result + F.Substring(Length(pDir)) + '=' + THashSHA2.GetHashStringFromFile(F) + ';';
end;

function Cycs(const pJ: TJSONValue): TArray<TJSONObject>;
begin
  Result:= C4Objs(pJ, 'cycles');
end;

function Written(const pC: TJSONObject): string;
begin
  var Names: TArray<string>:= nil;
  for var S: string in C4Strs(pC, 'written') do
    Names:= Names + [TPath.GetFileName(S.Replace('/', '\'))];
  TArray.Sort<string>(Names);
  Result:= string.Join(',', Names);
end;

function OneIterVerified(const pF: TPaFix): Boolean;
begin
  var C: TArray<TJSONObject>:= Cycs(pF.J);
  Result:= (Length(C) = 1) and C4IsTrue(C[0], 'verified');
end;

function TPartAll.RunStub(const pTag, pMode: string; const pExtra: array of string; out pLog: string): TPaFix;
begin
  var D: TPaProj:= NewDemo(pTag);
  var Log: string:= FFx.P(pTag + '-stub.log');
  var Stub: string:= FFx.P('stub-child.bat');
  var Ex: TArray<string>:= ['--part', 'all', '--apply'];
  for var E: string in pExtra do
    Ex:= Ex + [E];
  Result:= RunFix(D, Ex, [ENV_CHILD, Stub, 'STUB_REAL', TDLPaths.EngineExe, 'STUB_MODE', pMode, 'STUB_LOG', Log], FLib);
  pLog:= (if TFile.Exists(Log) then TFile.ReadAllText(Log, TEncoding.ASCII) else '');
end;

procedure TPartAll.Run;  // dl:ok too-many-exit-points@5e82 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
begin
  var A: TPaProj:= NewDemo('a');
  FRec.Add(ID_SETUP, TFile.Exists(A.Db));
  var R: TPaFix:= RunFix(A, ['--part', 'all', '--apply'], [], FLib);
  var Cys: TArray<TJSONObject>:= Cycs(R.J);
  var CysDoc: string:= R.Out.Trim;
  FRec.Add('a: exit 0', R.Exit = 0, 'exit=' + R.Exit.ToString + ' ' + R.Out);
  FRec.Add('a: document is cycle-fix/1, mode apply, part all', (C4Str(R.J, 'schema') = 'cycle-fix/1') and (C4Str(R.J, 'mode') = 'apply')
    and (C4Str(R.J, 'part') = 'all'), R.Out);
  FRec.Add('a: cycles[] has 2 iterations', Length(Cys) = 2, 'count=' + Length(Cys).ToString + ' ' + R.Out);
  FRec.Add('a: iterations = 2', C4Str(R.J, 'iterations') = '2', R.Out);
  FRec.Add('a: iteration 1 is Part A', (Length(Cys) > 0) and SameText(C4Str(Cys[0], 'part'), 'a'));
  FRec.Add('a: iteration 2 is Part B', (Length(Cys) > 1) and SameText(C4Str(Cys[1], 'part'), 'b'));
  FRec.Add('a: Part B cuts demoaudit->democonfig', (Length(Cys) > 1) and C4Rx(C4Str(Cys[1], 'edge'), 'demoaudit\s*->\s*democonfig'));
  var Good: Integer:= 0;
  for var C: TJSONObject in Cys do
    if (C4Len(C, 'written') > 0) and (C4Str(C, 'compile.status') = 'ok') and C4IsTrue(C, 'verified') then
      Inc(Good);
  FRec.Add('a: every iteration wrote files, compiled ok and verified', Good = 2);
  FRec.Add('a: ok = true, exit_code 0', C4IsTrue(R.J, 'ok') and (C4Str(R.J, 'exit_code') = '0'), R.Out);
  var Cyc: string:= CyclesText(A);
  FRec.Add('a: cycles on the re-indexed DB: group 1 gone, 2 groups left', C4Rx(Cyc, '(?m)^2 circular unit group\(s\) found( \(plus \d+ library-copy group\(s\)\))?:') and not C4Rx(Cyc, 'demologger'), Cyc);

  R:= RunFix(A, ['--unit', 'demogageport', '--part', 'all', '--apply'], [], FLib);
  FRec.Add('b: exit 0, 1 iteration, verified', (R.Exit = 0) and OneIterVerified(R), 'exit=' + R.Exit.ToString + ' ' + R.Out);
  R:= RunFix(A, ['--unit', 'demoblueprint', '--part', 'all', '--apply'], [], FLib);
  FRec.Add('c: exit 0, 1 iteration, verified', (R.Exit = 0) and OneIterVerified(R), 'exit=' + R.Exit.ToString + ' ' + R.Out);
  Cyc:= CyclesText(A);
  FRec.Add(ID_C_FINAL, C4Rx(Cyc, 'No circular unit dependencies found\.'), Cyc);

  var P: TPaProj:= NewDemo('p');
  var PlanTxt: string:= FFx.P('part-a-report.md');
  FFx.OutOnly:= True;
  try
    TFile.WriteAllText(PlanTxt, FFx.Run(['cycles', '--plan', '--db', P.Db, '--library-db', C_NONE]).Out, TEncoding.ASCII);
  finally
    FFx.OutOnly:= False;
  end;
  var O: string:= FFx.P('p-original');
  TT170ai.CopyFixture(DEMO_REL, O);
  var Ra: TPaFix:= RunFix(P, ['--unit', 'demologger', '--apply', '--no-backup'], [], FLib);
  FRec.Add('d: setup: the Part A apply (one iteration) exit 0', Ra.Exit = 0, 'exit=' + Ra.Exit.ToString + ' ' + Ra.Out);
  var RaC: TArray<TJSONObject>:= Cycs(Ra.J);
  var PartA: string:= (if Length(RaC) > 0 then Written(RaC[0]) else '');
  var AllF: string:= (if Length(Cys) > 0 then Written(Cys[0]) else '');
  FRec.Add('d: iteration 1 of (a) wrote the same files as the single Part A apply', PartA = AllF, PartA + ' vs ' + AllF);
  var Sc: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\score-cycle-playbook.ps1'), '-Original', O, '-Edited', P.Proj,
    '-Report', PlanTxt, '-Project', DPROJ, '-RunExe', '-Exe', TDLPaths.EngineExe], FFx.Work);
  FRec.Add('d: SCORE: PASS 4/4', C4Rx(Sc.Both, 'SCORE: PASS 4/4'), Sc.Both);

  var E: TPaProj:= NewDemo('e');
  var HE: string:= TreeHash(E.Proj);
  R:= RunFix(E, ['--part', 'all'], [], FLib);
  FRec.Add('e: exit 2', R.Exit = 2, 'exit=' + R.Exit.ToString + ' ' + R.Out);
  FRec.Add('e: names --apply and the stale line numbers', C4Rx(C4Str(R.J, 'error'), '--apply') and C4Rx(C4Str(R.J, 'error'), 'stale line numbers'), R.Out);
  FRec.Add('e: nothing written', TreeHash(E.Proj) = HE);

  var F: TPaProj:= NewDemo('f');
  var HF: string:= TreeHash(F.Proj);
  R:= RunFix(F, ['--part', 'all', '--apply'], [ENV_BREAK, '3'], FLib);
  var FC: TArray<TJSONObject>:= Cycs(R.J);
  FRec.Add('f: exit 1', R.Exit = 1, 'exit=' + R.Exit.ToString + ' ' + R.Out);
  FRec.Add('f: cycles[] holds the failing iteration only, rolled back', (Length(FC) = 1) and C4IsTrue(FC[0], 'rolled_back'), R.Out);
  var Ce: Integer:= 0;
  if Length(FC) > 0 then
    for var X: TJSONObject in C4Objs(FC[0], 'refusals') do
      if C4Str(X, 'kind') = 'compile-error' then
        Inc(Ce);
  FRec.Add('f: refusal compile-error', Ce = 1, R.Out);
  FRec.Add('f: stopped says iteration 1 ended', C4Rx(C4Str(R.J, 'stopped'), 'iteration 1'), R.Out);
  FRec.Add('f' + ID_TREE, TreeHash(F.Proj) = HF);

  var G: TPaProj:= NewDemo('g');
  var HG: string:= TreeHash(G.Proj);
  R:= RunFix(G, ['--unit', 'demouiconnect', '--part', 'all', '--apply'], [], C_NONE);
  var GC: TArray<TJSONObject>:= Cycs(R.J);
  FRec.Add('g: exit 1', R.Exit = 1, 'exit=' + R.Exit.ToString + ' ' + R.Out);
  FRec.Add('g: cycles[0] verdict refused, nothing written', (Length(GC) = 1) and (C4Str(GC[0], 'verdict') = C_MODE_REFUSED), R.Out);
  FRec.Add('g' + ID_TREE, TreeHash(G.Proj) = HG);

  var H: TPaProj:= NewDemo('h');
  var HH: string:= TreeHash(H.Proj);
  var Stale: string:= FFx.P('stale-success.json');
  TFile.WriteAllText(Stale, CysDoc + #13#10, TEncoding.ASCII);
  R:= RunFix(H, ['--part', 'all', '--apply'], [ENV_CHILD, TPath.Combine(FFx.P('no-such-dir'), 'drag-lint.exe'), ENV_PLANT, Stale], FLib);
  FRec.Add('h: exit 2, not the planted success', (R.Exit = 2) and (R.J <> nil) and (C4Str(R.J, 'ok') = 'false'), 'exit=' + R.Exit.ToString + ' ' + R.Out);
  FRec.Add('h: no iteration was recorded from the stale file', Length(Cycs(R.J)) = 0, R.Out);
  FRec.Add('h: error says the loop could not continue', C4Str(R.J, 'error') <> '', R.Out);
  FRec.Add('h' + ID_TREE, TreeHash(H.Proj) = HH);

  TFile.WriteAllText(FFx.P('stub-child.bat'), '@echo off' + #13#10 + 'if "%~3"=="--apply" goto it' + #13#10 + '"%STUB_REAL%" %*' + #13#10 + 'exit /b %errorlevel%' + #13#10
    + ':it' + #13#10 + 'echo %* >> "%STUB_LOG%"' + #13#10 + 'if "%STUB_MODE%"=="empty" echo {"schema":"cycle-fix/1","cycles":[]}' + #13#10
    + 'if "%STUB_MODE%"=="refused" echo {"schema":"cycle-fix/1","cycles":[],"refusals":[{"kind":"dirty-baseline","symbol":"","file":"","line":0,"reason":"stub"}],"ok":false,"exit_code":1}' + #13#10
    + 'if "%STUB_MODE%"=="noop" echo {"schema":"cycle-fix/1","cycles":[{"n":1,"part":"a","edge":"stub->stub","written":["x.pas"],"verified":true,"rolled_back":false}],"ok":true,"exit_code":0}' + #13#10
    + 'if "%STUB_MODE%"=="refused" exit /b 1' + #13#10 + 'exit /b 0' + #13#10, TEncoding.ASCII);
  var Log: string;
  R:= RunStub('i', C_MODE_REFUSED, [], Log);
  FRec.Add(ID_I_EXIT, R.Exit = 1, 'exit=' + R.Exit.ToString + ' ' + R.Out);
  var IC: TArray<TJSONObject>:= Cycs(R.J);
  var Kind: string:= '';
  if Length(IC) > 0 then
    Kind:= (if Length(C4Objs(IC[0], 'refusals')) > 0 then C4Str(C4Objs(IC[0], 'refusals')[0], 'kind') else '');
  FRec.Add(ID_I_SYN, (Length(IC) = 1) and (C4Str(IC[0], 'verdict') = C_MODE_REFUSED) and (Kind = 'dirty-baseline'), R.Out);
  R:= RunStub('j', 'empty', [], Log);
  FRec.Add('j: exit 2', (R.Exit = 2) and (C4Str(R.J, 'ok') = 'false'), 'exit=' + R.Exit.ToString + ' ' + R.Out);
  FRec.Add('j: error names the empty child', C4Rx(C4Str(R.J, 'error'), 'planned no group'), R.Out);
  R:= RunStub('k', 'noop', ['--library-db', FLib, '--rules-dir', FFx.Work], Log);
  FRec.Add('k: exit 1', R.Exit = 1, 'exit=' + R.Exit.ToString + ' ' + R.Out);
  FRec.Add('k: stopped = no edge is cuttable, after 1 iteration', C4Rx(C4Str(R.J, 'stopped'), 'no edge is cuttable') and (C4Str(R.J, 'iterations') = '1'), R.Out);
  FRec.Add('k: the child got both --library-db and --rules-dir', (C4Cnt(Log, '--library-db') = 2) and Log.Contains('--rules-dir'), Log);
end;

procedure TDLT170aiCyclefixPartAllTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT170ai.CanRun then
  begin
    FSkip:= 'SKIP: no rsvars.bat or no platform library DB';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170aipartall');
  try
    try
      var Lib: string:= Fx.P('library-copy.sqlite');
      TFile.Copy(TT170ai.LibraryDb, Lib, True);
      var S: TPartAll:= TPartAll.Create(Fx, FRec, Lib);
      try
        S.Run;
      finally
        S.Free;
      end;
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170aiCyclefixPartAllTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aiCyclefixPartAllTest.T170aiCyclefixPartAllCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170aiCyclefixPartAllCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170aiCyclefixPartAllTest);

end.
