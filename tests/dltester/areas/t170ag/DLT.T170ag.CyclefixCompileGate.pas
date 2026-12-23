unit DLT.T170ag.CyclefixCompileGate;

/// <summary>Twin of the retired tests\autotest\run_cyclefix_compile_gate.ps1 (E18 Task 10): the compile gate of `cycles --fix` on a
/// scratch copy of circular-demo -- (a) a clean baseline, (b) a dirty baseline refused with no write, (c) --no-compile, (d) the R4
/// repairs on canned dcc lines through DRAGLINT_CYCLEFIX_REPAIR_PROBE with their no-repair CONTROLS, (e) the REAL build through
/// CompileAfter after DRAGLINT_CYCLEFIX_BREAK (break, repair once, clean build) with its no-repair CONTROL, (f) both seams ignored for a
/// project / probe tree outside TEMP.</summary>
/// <remarks>45 checks -> 45 tests, check for check; ids = the runner's label text (the d4 loop's three labels carry the first 45
/// characters of their canned line, as the runner prints them). The script runs once in [SetupFixture] into a TC4Rec; the engine is
/// SPAWNED (TT4e6Fx index runs, `cycles --fix` through the dcc gate TT4eDcc.GatedRun, because the baseline and after builds run dcc).
/// Library (the long library-copy design of area t170ag): `--library-db` is ALWAYS a copy -- the file the env var
/// DLTESTER_AG_LIBRARY_DB names (a lane's private copy), else a copy of the platform library made in the scratch folder, as the runner
/// did, and deleted with it. The live library is never passed. RAD Studio missing, or no library to copy, records the runner's SKIP
/// text for every id. The (f) project lies under %LOCALAPPDATA% (outside TEMP, as in the runner) and is deleted in a finally.
/// Category t170ag. Not thread-safe; one scratch folder per fixture.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_compile_gate.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixCompileGateTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id (the runner's label).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT170agCyclefixCompileGateCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T4e.Dcc,
  DLT.T4e6.Common,
  DLT.T170ag.Common;  // dl:unit DLT.T170ag.Common accepted

const
  BUILD_TIMEOUT = '1800';
  DETAIL_MAX = 400;
  LABEL_CUT = 45;
  LINE_CAST = 57;
  LINE_PTR = 28;
  LINE_USES = 49;
  LINE_PTR_USE = 81;
  IMPL_DETAIL = 120;
  L57_BROKEN = '  with Sender as IDemoGagePortSurface do';
  L57_CAST = '  with TComponent(Sender) as IDemoGagePortSurface do';
  ERR_D4A = 'DemoUIConnect.pas(61): error E2066: Missing operator or semicolon [C:\x\CircularDemo.dproj]';
  ERR_D4B = 'DemoUIConnect.pas(60): error E2003: Undeclared identifier: ''Log'' [C:\x\CircularDemo.dproj]';
  ERR_D4C = 'DemoUIConnect.pas(57): error E2029: '')'' expected but identifier ''X'' found [C:\x\CircularDemo.dproj]';

type
  /// <summary>One `cycles --fix` run: exit code, stdout, stderr, parsed stdout JSON (owned by the script).</summary>
  TGateRun = record
    Code: Integer;
    Out: string;
    Err: string;
    J: TJSONValue;
  end;

  /// <summary>A demo copy, indexed.</summary>
  TDemo = record
    Proj: string;
    Dproj: string;
    Db: string;
  end;

  /// <summary>The runner script: owns the fixture, the library copy decision and the parsed JSON.</summary>
  TGateScript = class  // dl:ok high-response@5d61 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: one helper class per ported runner script calls many engine entry points by design
  strict private
    FFx: TT4e6Fx;
    FRec: TC4Rec;
    FLib: string;
    FJson: TObjectList<TJSONValue>;
    function Demo: string;
    procedure Check(const pId: string; pOk: Boolean; const pDetail: string = '');
    class procedure CopyTree(const pFrom, pTo: string); static;
    class function SrcHash(const pDir: string): string; static;
    class procedure ReplaceText(const pPath, pFrom, pTo: string); static;
    class function LineOf(const pPath: string; pNo: Integer): string; static;
    function NewDemo(const pTag, pRoot: string; pDirty: Boolean): TDemo;
    function RunFix(const pD: TDemo; const pExtra, pEnv: array of string; pJson: Boolean = True): TGateRun;
    function NewTree(const pTag, pProj, pShadow: string): string;
    function Canned(const pTag: string; const pLines: array of string): string;
    procedure PartA(const pD: TDemo);
    procedure PartB;
    procedure PartC(const pD: TDemo);
    procedure PartDE(const pD: TDemo);
    procedure PartF(const pD: TDemo);
  public
    constructor Create(pRec: TC4Rec; const pLib: string);
    destructor Destroy; override;
    /// <summary>Runs the script top to bottom.</summary>
    procedure Execute;
  end;

function Ids: TArray<string>;
begin
  Result:= ['setup: demo indexed',
    'a: exit 0', 'a: baseline.status = ok (top level)', 'a: baseline.seconds > 0', 'a: the cycle carries baseline.status = ok',
    'a: verdict mechanical', 'a: text run prints the baseline timing',
    'b: exit 1', 'b: refusals[0].kind = dirty-baseline', 'b: baseline.status = error', 'b: baseline.errors[0] is a dcc error line',
    'b: no source file written', 'b: nothing staged', 'b: text run: exit 1, names dirty-baseline and the dcc line',
    'c: dry run accepts --no-compile (exit 0)', 'c: baseline.status = skipped', 'c: --apply --no-compile -> exit 2',
    'c: --apply --no-compile names the rule',
    'e1: BREAK=1 dry run exit 0', 'e1: stderr announces TEST BREAK active', 'e1: the staged line 57 lost its cast',
    'd1: stderr announces the probe', 'd1: exactly one repair', 'd1: repairs[0] = {E2015, DemoUIConnect.pas, 57, cast}',
    'd1: line 57 rewritten through TComponent',
    'd2: repairs[0] = {E2003, DemoUIConnect.pas, 49, uses}', 'd2: DemoGagePort.Untangle is in the IMPLEMENTATION uses',
    'e2: BREAK=2 stages the pointer type as a TFunc-style reference',
    'd3: repairs[0] = {E2010, DemoBlueprint.ViewModel.pas, 81, pointer type}', 'd3: line 28 re-emitted from the signature',
    'd4a: no repair for [' + Copy(ERR_D4A, 1, LABEL_CUT) + '...]',
    'd4b: no repair for [' + Copy(ERR_D4B, 1, LABEL_CUT) + '...]',
    'd4c: no repair for [' + Copy(ERR_D4C, 1, LABEL_CUT) + '...]',
    'd4: the tree is byte-identical (no retry, no write)'];
  for var P: string in ['e1b|E2015', 'e2b|E2010'] do
  begin
    var Tag: string:= P.Split(['|'])[0];
    Result:= Result + [Tag + ': real dcc: compile.status = ok after the repair', Tag + ': repairs[0].code = ' + P.Split(['|'])[1] +
      ', two builds', Tag + ': the after build is timed'];
  end;
  Result:= Result + ['e3 control: status error, one build, no repair', 'e3 control: compile.errors carry {file,line,code,message}',
    'f: outside TEMP: exit 0, no TEST BREAK notice', 'f: outside TEMP: the staged line keeps its cast',
    'f: probe tree outside TEMP: no notice, no repair, no write'];
end;

{ JSON readers: the PowerShell property path on ConvertFrom-Json output; a missing node reads as '' / 0 / no elements. }

function JStr(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if not Assigned(pJ) then Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if Assigned(V) and (V is not TJSONNull) then
    Result:= V.Value;
end;

function JNum(pJ: TJSONValue; const pPath: string): Double;
begin
  Result:= StrToFloatDef(JStr(pJ, pPath), 0, TFormatSettings.Invariant);
end;

{ @(<path>).Count of the runner: an array counts its elements; anything else -- a missing node, a JSON null, no JSON at all --
  counts 1, because PowerShell's @($null) is a one-element array. }
function JCount(pJ: TJSONValue; const pPath: string): Integer;
begin
  Result:= 1;
  if not Assigned(pJ) then Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

function JText(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if not Assigned(pJ) then Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if Assigned(V) then
    Result:= V.ToJSON;
end;

function ToArr(const pA: array of string): TArray<string>;
begin
  SetLength(Result, Length(pA));
  for var K: Integer:= 0 to High(pA) do
    Result[K]:= pA[K];
end;

function Cut(const pText: string): string;
begin
  Result:= Copy(pText, 1, DETAIL_MAX);
end;

function RxI(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

{ TGateScript }

constructor TGateScript.Create(pRec: TC4Rec; const pLib: string);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= TT4e6Fx.Create('t170agcompilegate');
  FJson:= TObjectList<TJSONValue>.Create(True);
  FLib:= pLib;
  if FLib = '' then
  begin
    { the runner's Copy-Item $LibraryDb $Lib: a copy in the scratch folder, dropped with it }
    FLib:= FFx.P('library-copy.sqlite');
    TFile.Copy(AG_LIBRARY_WIN64, FLib, True);
  end;
end;

destructor TGateScript.Destroy;
begin
  FJson.Free;
  FFx.Free;
  inherited Destroy;
end;

function TGateScript.Demo: string;
begin
  Result:= TDLPaths.Repo('circular-demo');
end;

procedure TGateScript.Check(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, Cut(pDetail));
end;

class procedure TGateScript.CopyTree(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    if MatchText(TPath.GetExtension(F), ['.pas', '.dpr', '.dproj']) then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

class function TGateScript.SrcHash(const pDir: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    begin
      if MatchText(TPath.GetExtension(F), ['.pas', '.dpr', '.dproj']) then
        L.Add(F);
    end;
    L.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    var Parts: TArray<string>:= nil;
    SetLength(Parts, L.Count);
    for var K: Integer:= 0 to L.Count - 1 do
      Parts[K]:= TPath.GetFileName(L[K]) + '=' + THashSHA2.GetHashStringFromFile(L[K]);
    Result:= string.Join(';', Parts);
  finally
    L.Free;
  end;
end;

class procedure TGateScript.ReplaceText(const pPath, pFrom, pTo: string);
begin
  var T: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  if not T.Contains(pFrom) then
    raise EAgFixture.Create('patch anchor not found in ' + pPath + ': ' + pFrom);
  TFile.WriteAllText(pPath, T.Replace(pFrom, pTo), TEncoding.ASCII);
end;

class function TGateScript.LineOf(const pPath: string; pNo: Integer): string;
begin
  Result:= '';
  if not TFile.Exists(pPath) then Exit;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  if pNo <= Length(Lines) then
    Result:= Lines[pNo - 1];
end;

function TGateScript.NewDemo(const pTag, pRoot: string; pDirty: Boolean): TDemo;  // dl:ok boolean-flag-parameter@4c08 -- REVIEWED 2026-12-22 PS24-03: mirrors the runner New-Demo -Patch (the one dirty demo) check for check
begin
  Result.Proj:= TPath.Combine(pRoot, pTag + '-proj');
  CopyTree(Demo, Result.Proj);
  if pDirty then
    ReplaceText(TPath.Combine(Result.Proj, 'DemoConfig.pas'), 'unit DemoConfig;', 'unit DemoConfigX;');
  Result.Db:= TPath.Combine(pRoot, pTag + '.sqlite');
  Result.Dproj:= TPath.Combine(Result.Proj, 'CircularDemo.dproj');
  FFx.IndexProject(Result.Dproj, Result.Db);
end;

function TGateScript.RunFix(const pD: TDemo; const pExtra, pEnv: array of string; pJson: Boolean): TGateRun;  // dl:ok boolean-flag-parameter@dd5d -- REVIEWED 2026-12-22 PS24-03: mirrors the runner Run-Fix -Json switch check for check
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', BUILD_TIMEOUT, '--project', pD.Dproj, '--db', pD.Db, '--library-db', FLib];
  A:= A + ToArr(pExtra);
  if pJson then
    A:= A + ['--format', 'json'];
  { env vars set for the call only (the runner's Set-Item Env: / Remove-Item); the spawned engine inherits them }
  for var E: string in pEnv do
    SetEnvironmentVariable(PChar(E.Split(['='])[0]), PChar(E.Substring(E.IndexOf('=') + 1)));
  var R: TDLProcResult;
  try
    R:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, FFx.Work);
  finally
    for var E: string in pEnv do
      SetEnvironmentVariable(PChar(E.Split(['='])[0]), nil);
  end;
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.J:= nil;
  if pJson then
  begin
    var P: Integer:= Result.Out.IndexOf('{');
    var Q: Integer:= Result.Out.LastIndexOf('}');
    if (P >= 0) and (Q > P) then
      Result.J:= TJSONObject.ParseJSONValue(Result.Out.Substring(P, Q - P + 1));
    if Assigned(Result.J) then
      FJson.Add(Result.J);
  end;
end;

function TGateScript.NewTree(const pTag, pProj, pShadow: string): string;
begin
  Result:= FFx.P(pTag + '-tree');
  CopyTree(pProj, Result);
  if TDirectory.Exists(pShadow) then
  begin
    for var F: string in TDirectory.GetFiles(pShadow) do
      TFile.Copy(F, TPath.Combine(Result, TPath.GetFileName(F)), True);
  end;
end;

function TGateScript.Canned(const pTag: string; const pLines: array of string): string;
begin
  Result:= FFx.P(pTag + '-errors.txt');
  TFile.WriteAllText(Result, string.Join(#13#10, ToArr(pLines)) + #13#10, TEncoding.ASCII);
end;

procedure TGateScript.PartA(const pD: TDemo);
begin
  var R: TGateRun:= RunFix(pD, ['--unit', 'demogageport', '--shadow-out', FFx.P('a-shadow')], []);
  Check('a: exit 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
  Check('a: baseline.status = ok (top level)', SameText(JStr(R.J, 'baseline.status'), 'ok'), R.Out);
  Check('a: baseline.seconds > 0', JNum(R.J, 'baseline.seconds') > 0, R.Out);
  Check('a: the cycle carries baseline.status = ok', SameText(JStr(R.J, 'cycles[0].baseline.status'), 'ok'), R.Out);
  Check('a: verdict mechanical', SameText(JStr(R.J, 'cycles[0].verdict'), 'mechanical'), R.Out);
  var T: TGateRun:= RunFix(pD, ['--unit', 'demogageport', '--shadow-out', FFx.P('a-shadow-txt')], [], False);
  Check('a: text run prints the baseline timing', RxI(T.Out, '(?m)^compile: baseline \d+\.\d s'), T.Out);
end;

procedure TGateScript.PartB;
begin
  var B: TDemo:= NewDemo('dirty', FFx.Work, True);
  var Before: string:= SrcHash(B.Proj);
  var ShB: string:= FFx.P('b-shadow');
  var R: TGateRun:= RunFix(B, ['--unit', 'demogageport', '--shadow-out', ShB], []);
  Check('b: exit 1', R.Code = 1, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
  Check('b: refusals[0].kind = dirty-baseline', SameText(JStr(R.J, 'refusals[0].kind'), 'dirty-baseline'), R.Out);
  Check('b: baseline.status = error', SameText(JStr(R.J, 'baseline.status'), 'error'), R.Out);
  Check('b: baseline.errors[0] is a dcc error line', RxI(JStr(R.J, 'baseline.errors[0]'), 'error E\d{4}'), R.Out);
  Check('b: no source file written', SameStr(SrcHash(B.Proj), Before));
  Check('b: nothing staged', not TDirectory.Exists(ShB) or (Length(TDirectory.GetFiles(ShB, '*', TSearchOption.soAllDirectories)) = 0));
  var T: TGateRun:= RunFix(B, ['--unit', 'demogageport', '--shadow-out', FFx.P('b-shadow-txt')], [], False);
  Check('b: text run: exit 1, names dirty-baseline and the dcc line', (T.Code = 1) and T.Out.Contains('dirty-baseline') and
    RxI(T.Out, 'error E\d{4}'), T.Out);
end;

procedure TGateScript.PartC(const pD: TDemo);
begin
  var R: TGateRun:= RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', FFx.P('c-shadow')], []);
  Check('c: dry run accepts --no-compile (exit 0)', R.Code = 0, 'exit=' + IntToStr(R.Code));
  Check('c: baseline.status = skipped', SameText(JStr(R.J, 'baseline.status'), 'skipped'), R.Out);
  var Ap: TGateRun:= RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--apply'], []);
  Check('c: --apply --no-compile -> exit 2', Ap.Code = 2, 'exit=' + IntToStr(Ap.Code));
  Check('c: --apply --no-compile names the rule', RxI(JStr(Ap.J, 'error'), 'no-compile'), Ap.Out);
end;

procedure TGateScript.PartDE(const pD: TDemo);
begin
  // (e1) BREAK=1 stages the broken cast
  var Sh1: string:= FFx.P('e1-shadow');
  var R: TGateRun:= RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', Sh1], ['DRAGLINT_CYCLEFIX_BREAK=1']);
  Check('e1: BREAK=1 dry run exit 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Err);
  Check('e1: stderr announces TEST BREAK active', R.Err.Contains('TEST BREAK active'), R.Err);
  var L57: string:= LineOf(TPath.Combine(Sh1, 'DemoUIConnect.pas'), LINE_CAST);
  Check('e1: the staged line 57 lost its cast', SameText(L57, L57_BROKEN), '[' + L57 + ']');

  // (d1) canned E2015 (plus the cascade dcc printed for it) -> one cast repair
  var Tr: string:= NewTree('d1', pD.Proj, Sh1);
  var Cn: string:= Canned('d1', ['DemoUIConnect.pas(57): error E2015: Operator not applicable to this operand type [C:\x\CircularDemo.dproj]',
    'DemoUIConnect.pas(60): error E2003: Undeclared identifier: ''Log'' [C:\x\CircularDemo.dproj]',
    'DemoUIConnect.pas(61): error E2066: Missing operator or semicolon [C:\x\CircularDemo.dproj]',
    'DemoGagePort.pas(61): error F2063: Could not compile used unit ''DemoUIConnect.pas'' [C:\x\CircularDemo.dproj]']);
  R:= RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', FFx.P('d1-shadow')],
    ['DRAGLINT_CYCLEFIX_REPAIR_PROBE=' + Tr + '|' + Cn, 'DRAGLINT_CYCLEFIX_BREAK=1']);
  Check('d1: stderr announces the probe', R.Err.Contains('TEST REPAIR PROBE active'), R.Err);
  Check('d1: exactly one repair', JCount(R.J, 'cycles[0].repairs') = 1, R.Out);
  Check('d1: repairs[0] = {E2015, DemoUIConnect.pas, 57, cast}', SameText(JStr(R.J, 'cycles[0].repairs[0].code'), 'E2015') and
    JStr(R.J, 'cycles[0].repairs[0].file').ToLower.EndsWith('demouiconnect.pas') and (JNum(R.J, 'cycles[0].repairs[0].line') = LINE_CAST) and  // dl:ok float-equality-comparison@111a -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: an integer JSON field or a file stamp read back unchanged; exact equality is the assertion
    RxI(JStr(R.J, 'cycles[0].repairs[0].action'), 'TComponent'), JText(R.J, 'cycles[0].repairs'));
  var Ln: string:= LineOf(TPath.Combine(Tr, 'DemoUIConnect.pas'), LINE_CAST);
  Check('d1: line 57 rewritten through TComponent', SameText(Ln, L57_CAST), Ln);

  // (d2) canned E2003 on the new interface -> the leaf joins the implementation uses
  var Sh0: string:= FFx.P('d0-shadow');
  RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', Sh0], []);  // dl:ok function-result-ignored@0b95 -- REVIEWED 2026-12-22 PS24-03: the staging run of the runner ($null = Run-Fix); only its shadow folder is read
  Tr:= NewTree('d2', pD.Proj, Sh0);
  ReplaceText(TPath.Combine(Tr, 'DemoUIConnect.pas'), '  DemoGagePort.Untangle; // <-- the edge', '  System.Classes; // <-- the edge');
  Cn:= Canned('d2', ['DemoUIConnect.pas(49): error E2003: Undeclared identifier: ''IDemoGagePortSurface'' [C:\x\CircularDemo.dproj]']);
  R:= RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', FFx.P('d2-shadow')], ['DRAGLINT_CYCLEFIX_REPAIR_PROBE=' + Tr + '|' + Cn]);
  Check('d2: repairs[0] = {E2003, DemoUIConnect.pas, 49, uses}', (JCount(R.J, 'cycles[0].repairs') = 1) and
    SameText(JStr(R.J, 'cycles[0].repairs[0].code'), 'E2003') and (JNum(R.J, 'cycles[0].repairs[0].line') = LINE_USES) and  // dl:ok float-equality-comparison@f09e -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: an integer JSON field or a file stamp read back unchanged; exact equality is the assertion
    RxI(JStr(R.J, 'cycles[0].repairs[0].action'), 'DemoGagePort\.Untangle'), JText(R.J, 'cycles[0].repairs'));
  var Txt: string:= TFile.ReadAllText(TPath.Combine(Tr, 'DemoUIConnect.pas'));
  var At: Integer:= Txt.IndexOf(#13#10'implementation'#13#10);
  var Impl: string:= (if At >= 0 then Txt.Substring(At) else '');
  Check('d2: DemoGagePort.Untangle is in the IMPLEMENTATION uses',
    RxI(Impl, '(?s)^\r\nimplementation\r\n\r\nuses\r\n  DemoGagePort\.Untangle,\r\n  System\.Classes;'), Copy(Impl, 1, IMPL_DETAIL));

  // (d3) canned E2010 on the pointer assignment -> the pointer type re-emitted
  var Sh2: string:= FFx.P('e2-shadow');
  RunFix(pD, ['--unit', 'demoblueprint', '--no-compile', '--shadow-out', Sh2], ['DRAGLINT_CYCLEFIX_BREAK=2']);  // dl:ok function-result-ignored@9596 -- REVIEWED 2026-12-22 PS24-03: the staging run of the runner ($null = Run-Fix); only its shadow folder is read
  var L28: string:= LineOf(TPath.Combine(Sh2, 'DemoBlueprint.Interfaces.pas'), LINE_PTR);
  Check('e2: BREAK=2 stages the pointer type as a TFunc-style reference',
    SameText(L28, '  TDemoBlueprintViewModelCreatePtr = reference to function(pFolderId: Integer): IDemoBlueprintViewModel;'), '[' + L28 + ']');
  Tr:= NewTree('d3', pD.Proj, Sh2);
  Cn:= Canned('d3', ['DemoBlueprint.ViewModel.pas(81): error E2010: Incompatible types: ''DemoBlueprint.Interfaces.TDemoBlueprintViewModelCreatePtr'' and ''Procedure'' [C:\x\CircularDemo.dproj]',
    'CircularDemo.dpr(36): error F2063: Could not compile used unit ''DemoBlueprint.ViewModel.pas'' [C:\x\CircularDemo.dproj]']);
  R:= RunFix(pD, ['--unit', 'demoblueprint', '--no-compile', '--shadow-out', FFx.P('d3-shadow')], ['DRAGLINT_CYCLEFIX_REPAIR_PROBE=' + Tr + '|' + Cn]);
  Check('d3: repairs[0] = {E2010, DemoBlueprint.ViewModel.pas, 81, pointer type}', (JCount(R.J, 'cycles[0].repairs') = 1) and
    SameText(JStr(R.J, 'cycles[0].repairs[0].code'), 'E2010') and (JNum(R.J, 'cycles[0].repairs[0].line') = LINE_PTR_USE) and  // dl:ok float-equality-comparison@d5a6 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: an integer JSON field or a file stamp read back unchanged; exact equality is the assertion
    JStr(R.J, 'cycles[0].repairs[0].file').ToLower.EndsWith('demoblueprint.viewmodel.pas') and
    RxI(JStr(R.J, 'cycles[0].repairs[0].action'), 'TDemoBlueprintViewModelCreatePtr'), JText(R.J, 'cycles[0].repairs'));
  Ln:= LineOf(TPath.Combine(Tr, 'DemoBlueprint.Interfaces.pas'), LINE_PTR);
  Check('d3: line 28 re-emitted from the signature',
    SameText(Ln, '  TDemoBlueprintViewModelCreatePtr = function(const pFolderId: Integer): IDemoBlueprintViewModel;'), Ln);

  // (d4) CONTROLS: another code, or E2003 on a name the plan does not provide -> no repair, no write
  Tr:= NewTree('d4', pD.Proj, Sh1);
  var H4: string:= SrcHash(Tr);
  for var C: string in ['d4a|' + ERR_D4A, 'd4b|' + ERR_D4B, 'd4c|' + ERR_D4C] do
  begin
    var Tag: string:= C.Substring(0, C.IndexOf('|'));
    var Line: string:= C.Substring(C.IndexOf('|') + 1);
    Cn:= Canned(Tag, [Line]);
    R:= RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', FFx.P(Tag + '-shadow')], ['DRAGLINT_CYCLEFIX_REPAIR_PROBE=' + Tr + '|' + Cn]);
    Check(Tag + ': no repair for [' + Copy(Line, 1, LABEL_CUT) + '...]', (R.Code = 0) and (JCount(R.J, 'cycles[0].repairs') = 0), R.Out);
  end;
  Check('d4: the tree is byte-identical (no retry, no write)', SameStr(SrcHash(Tr), H4));

  // (e) the REAL build through CompileAfter: break -> R4 repair -> clean build
  for var C: string in ['e1b|demogageport|1|E2015', 'e2b|demoblueprint|2|E2010'] do
  begin
    var P: TArray<string>:= C.Split(['|']);
    var Sh: string:= FFx.P(P[0] + '-stage');
    RunFix(pD, ['--unit', P[1], '--no-compile', '--shadow-out', Sh], ['DRAGLINT_CYCLEFIX_BREAK=' + P[2]]);  // dl:ok function-result-ignored@9839 -- REVIEWED 2026-12-22 PS24-03: the staging run of the runner ($null = Run-Fix); only its shadow folder is read
    Tr:= NewTree(P[0], pD.Proj, Sh);
    R:= RunFix(pD, ['--unit', P[1], '--no-compile', '--shadow-out', FFx.P(P[0] + '-shadow')],
      ['DRAGLINT_CYCLEFIX_REPAIR_PROBE=' + Tr, 'DRAGLINT_CYCLEFIX_BREAK=' + P[2]]);
    Check(P[0] + ': real dcc: compile.status = ok after the repair', SameText(JStr(R.J, 'cycles[0].compile.status'), 'ok'),
      JText(R.J, 'cycles[0].compile'));
    Check(P[0] + ': repairs[0].code = ' + P[3] + ', two builds', (JCount(R.J, 'cycles[0].repairs') >= 1) and
      SameText(JStr(R.J, 'cycles[0].repairs[0].code'), P[3]) and (JNum(R.J, 'cycles[0].compile.builds') = 2), JText(R.J, 'cycles[0]'));  // dl:ok float-equality-comparison@1a78 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: an integer JSON field or a file stamp read back unchanged; exact equality is the assertion
    Check(P[0] + ': the after build is timed', JNum(R.J, 'cycles[0].compile.seconds') > 0);
  end;
  // CONTROL: a break no repair covers -> one build, error, no repair
  var Sh3: string:= FFx.P('e3-stage');
  RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', Sh3], []);  // dl:ok function-result-ignored@92ab -- REVIEWED 2026-12-22 PS24-03: the staging run of the runner ($null = Run-Fix); only its shadow folder is read
  Tr:= NewTree('e3', pD.Proj, Sh3);
  ReplaceText(TPath.Combine(Tr, 'DemoUIConnect.pas'), '  if not Supports(Sender, IDemoGagePortSurface) then', '  if not Supports(Sender, IDemoGagePortSurface) the');
  R:= RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', FFx.P('e3-shadow')], ['DRAGLINT_CYCLEFIX_REPAIR_PROBE=' + Tr]);
  Check('e3 control: status error, one build, no repair', SameText(JStr(R.J, 'cycles[0].compile.status'), 'error') and
    (JNum(R.J, 'cycles[0].compile.builds') = 1) and (JCount(R.J, 'cycles[0].repairs') = 0), JText(R.J, 'cycles[0]'));  // dl:ok float-equality-comparison@9df3 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: an integer JSON field or a file stamp read back unchanged; exact equality is the assertion
  Check('e3 control: compile.errors carry {file,line,code,message}', (JCount(R.J, 'cycles[0].compile.errors') >= 1) and
    RxI(JStr(R.J, 'cycles[0].compile.errors[0].code'), '^[EF]\d{4}$') and (JNum(R.J, 'cycles[0].compile.errors[0].line') > 0),
    JText(R.J, 'cycles[0].compile'));
  PartF(pD);
end;

procedure TGateScript.PartF(const pD: TDemo);
begin
  // (f) the BREAK seam is ignored outside %TEMP% / C:\TEMP
  var OutRoot: string:= TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'dltester-cyclefix-gate-' + TDLWorkDir.UniqueTag);  // dl-hyg:ok PS24-03: (f) needs a project OUTSIDE TEMP, as the runner's %LOCALAPPDATA% root; deleted in the finally
  try
    TDirectory.CreateDirectory(OutRoot);
    var O: TDemo:= NewDemo('outside', OutRoot, False);
    var ShO: string:= FFx.P('f-shadow');
    var R: TGateRun:= RunFix(O, ['--unit', 'demogageport', '--no-compile', '--shadow-out', ShO], ['DRAGLINT_CYCLEFIX_BREAK=1']);
    Check('f: outside TEMP: exit 0, no TEST BREAK notice', (R.Code = 0) and not R.Err.Contains('TEST BREAK'), R.Err);
    var StagedLine: string:= LineOf(TPath.Combine(ShO, 'DemoUIConnect.pas'), LINE_CAST);
    Check('f: outside TEMP: the staged line keeps its cast', SameText(StagedLine, L57_CAST), '[' + StagedLine + ']');
    // the probe is ignored for a tree outside TEMP (its POSITIVE control is d1: same lines, tree under TEMP)
    var Src: string:= TPath.Combine(FFx.P('e1-shadow'), 'DemoUIConnect.pas');
    if TFile.Exists(Src) then
      TFile.Copy(Src, TPath.Combine(O.Proj, 'DemoUIConnect.pas'), True);
    var HO: string:= SrcHash(O.Proj);
    var Cn: string:= Canned('f', ['DemoUIConnect.pas(57): error E2015: Operator not applicable to this operand type']);
    R:= RunFix(pD, ['--unit', 'demogageport', '--no-compile', '--shadow-out', FFx.P('f-shadow2')], ['DRAGLINT_CYCLEFIX_REPAIR_PROBE=' + O.Proj + '|' + Cn]);
    Check('f: probe tree outside TEMP: no notice, no repair, no write', not R.Err.Contains('TEST REPAIR PROBE') and
      (JCount(R.J, 'cycles[0].repairs') = 0) and SameStr(SrcHash(O.Proj), HO), R.Err);
  finally
    if TDirectory.Exists(OutRoot) then
      TDirectory.Delete(OutRoot, True);
  end;
end;

procedure TGateScript.Execute;
begin
  var D: TDemo:= NewDemo('base', FFx.Work, False);
  Check('setup: demo indexed', TFile.Exists(D.Db));
  PartA(D);
  PartB;
  PartC(D);
  PartDE(D);
end;

{ TDLT170agCyclefixCompileGateTest }

procedure TDLT170agCyclefixCompileGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Lib: string:= GetEnvironmentVariable('DLTESTER_AG_LIBRARY_DB');
  if not TT4eDcc.Available then
    FSkip:= 'SKIP: no rsvars.bat -- the compile gate needs dcc'
  else if (Lib = '') and not TFile.Exists(AG_LIBRARY_WIN64) then
    FSkip:= 'SKIP: no platform library to copy (' + AG_LIBRARY_WIN64 + ')';
  if FSkip <> '' then
    Exit;
  var S: TGateScript:= TGateScript.Create(FRec, Lib);
  try
    S.Execute;
  finally
    S.Free;
  end;
end;

procedure TDLT170agCyclefixCompileGateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixCompileGateTest.TT170agCyclefixCompileGateCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixCompileGateCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixCompileGateTest);

end.
