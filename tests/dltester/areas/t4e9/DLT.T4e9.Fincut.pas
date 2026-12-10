unit DLT.T4e9.Fincut;

/// <summary>Twin of run_v152_FINCUT.ps1: lane FINCUT (1.52, ruling B9a): `cycles --plan` / `--fix` plan a routine-call inversion whose consumer calls the declaring unit from its FINALIZATION section when the consumer already initializes before the declaring unit (cases A three units and B two units: planned, step says "finalization order: unchanged", JSON final_order, apply through the compile gate, untouched and applied program built and run with identical stdout); C (consumer later) and D (conditional uses entry) stay refused.</summary>
/// <remarks>FIXDCC: the `cycles --fix --apply` runs through TT4eDcc.GatedRun, the msbuilds through TT4e9.GatedBat, all in scratch copies of tests\fixtures\cyclefix\finp3 (never the tree); plan / JSON on the process route. rsvars.bat missing -> the runner SKIP for every id. The runner prints dynamic text into some check names (leaf, init order); the ids here are static, the text is in the failure detail. 19 checks -> 19 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FINCUT.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9FincutTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9FincutCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  FIXTURE = 'tests\fixtures\cyclefix\finp3';
  PROJ_NAME = 'FinP3';
  BUILD_TIMEOUT_S = 1800;
  CUT_RX = '(?m)^- `fp3a -> fp3b`: recipe: routine-call inversion -- \*\*cut by this plan\*\*';
  REFUSED_RX = '(?m)^- `fp3a -> fp3b`:.*?`FP3BReport` \(procedure\): refused: finalization-order -- (.*)$';
  UNCHANGED = 'finalization order: unchanged by the cut: `FP3B` is finalized before `FP3A` with the cycle as written and after the cut';
  C_C1 = 'c.1 fp3a -> fp3b refused: "after the cut `FP3B` is finalized first"';
  C_C2 = 'c.2 no unchanged-order line on the refused twin';
  C_D1 = 'd.1 refused: the order depends on a conditional uses entry (FP3C.pas:N)';

type
  /// <summary>New-Proj's result.</summary>
  TFcProj = record
    Root, Dproj, Db: string;
  end;

function CfId(const pTag: string; pN: Integer): string;
const
  TXT: array[1..8] of string = ('the plan cuts fp3a -> fp3b (no finalization-order refusal)',
    'the step says the finalization order is unchanged and names the .dpr',
    'JSON: the chosen edge carries final_order with the unchanged line', 'the untouched copy builds',
    '--fix --apply: exit 0, no refusal (compile gate passed)',
    'the cut is applied and the copy builds (independent msbuild)', 'the applied program keeps its init and fin order',
    'stdout byte-identical; FP3B''s name already empty at FP3A''s finalization before and after');
begin
  Result:= pTag + '.' + pN.ToString + ' ' + TXT[pN];  // dl:ok index-possibly-out-of-range@2528 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var Tag: string in ['a', 'b'] do
    for var N: Integer:= 1 to 8 do  // dl:ok magic-literal@c4a5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Result:= Result + [CfId(Tag, N)];
  Result:= Result + [C_C1, C_C2, C_D1];
end;

procedure EditText(const pPath, pFrom, pTo: string);  // dl:ok duplicate-code@702a -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var T: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  var F: string:= pFrom.Replace(#13#10, #10).Replace(#10, #13#10);
  if not T.Contains(F) then
    raise ET4e9.CreateFmt('patch anchor not found in %s: %s', [pPath, pFrom]);
  TFile.WriteAllText(pPath, T.Replace(F, pTo.Replace(#13#10, #10).Replace(#10, #13#10)), TEncoding.ASCII);
end;

procedure SetDprOrder(const pRoot: string; const pOrder: array of string);
begin
  var Dpr: string:= TPath.Combine(pRoot, PROJ_NAME + '.dpr');
  var T: string:= TFile.ReadAllText(Dpr, TEncoding.ASCII);
  var List: string:= '';
  for var U: string in pOrder do
    List:= List + (if List = '' then '' else ','#13#10) + '  ' + U + ' in ''' + U + '.pas''';
  T:= TRegEx.Replace(T, 'uses\r\n.*?;\r\n', 'uses'#13#10 + List + ';'#13#10, [roSingleLine]);
  TFile.WriteAllText(Dpr, T, TEncoding.ASCII);
end;

// FP3A uses FP3B only: a two-unit cycle FP3A <-> FP3B (FP3C stays in the program, outside the cycle).
procedure SetTwoUnit(const pRoot: string);
begin
  var A: string:= TPath.Combine(pRoot, 'FP3A.pas');
  EditText(A, 'uses'#10'  FP3C, FP3B;', 'uses'#10'  FP3B;');
  EditText(A, '  GPing:= @FP3CPing;'#10, '');
  EditText(A, 'var'#10'  GPing: procedure;'#10#10, '');
end;

function NewProj(pFx: TT4e9Fx; const pTag: string; const pOrder: array of string; pTwoUnit, pIndex: Boolean): TFcProj;  // dl:ok boolean-flag-parameter@ecd6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  Result.Root:= pFx.P(pTag);
  TDirectory.CreateDirectory(Result.Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
    if ' .pas .dpr .dproj .inc '.Contains(' ' + TPath.GetExtension(F).ToLower + ' ') then
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  SetDprOrder(Result.Root, pOrder);
  if pTwoUnit then
    SetTwoUnit(Result.Root);
  Result.Dproj:= TPath.Combine(Result.Root, PROJ_NAME + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  if pIndex then
    pFx.IndexProj(Result.Dproj, Result.Db, ['--library-db', 'none']);
end;

// the runner's Invoke-Build: msbuild of the project's .dproj (Win64 Debug, into the project folder, a scratch copy)
function Built(const pP: TFcProj; const pBat: string; out pErrors: string): Boolean;
begin
  var R: TDLProcResult:= TT4e9.GatedBat(TPath.GetDirectoryName(pP.Root), pBat, ['cd /d "' + pP.Root + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pP.Dproj + '"']);
  var Errs: TStringList:= TStringList.Create;
  try
    Errs.Sorted:= True;
    Errs.Duplicates:= dupIgnore;
    for var M: TMatch in TRegEx.Matches(R.StdOut, '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$') do
      Errs.Add(M.Value.Trim);
    pErrors:= string.Join(' | ', Errs.ToStringArray);
    Result:= C4Rx(R.StdOut, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
  finally
    Errs.Free;
  end;
end;

function RunProgram(const pP: TFcProj): string;
begin
  var Exe: string:= TPath.Combine(pP.Root, 'Win64\Debug\' + PROJ_NAME + '.exe');
  if not TFile.Exists(Exe) then
    Exit('<no exe>');
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function UsesOf(const pPath: string): TArray<string>;
begin
  var T: string:= TRegEx.Replace(TFile.ReadAllText(pPath, TEncoding.ASCII), '(?m)//.*$', '');
  Result:= [];
  for var M: TMatch in TRegEx.Matches(T, '\buses\s+([^;]+);', [roIgnoreCase, roSingleLine]) do
    for var E: string in M.Groups[1].Value.Split([',']) do
    begin
      var Name: string:= TRegEx.Split(E, '\s+in\s+', [roIgnoreCase])[0].Trim;
      if Name <> '' then
        Result:= Result + [Name];
    end;
end;

function WordLines(const pOut, pWord: string): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pOut, '(?m)^' + pWord + ' (\w+)') do
    Result:= Result + (if Result = '' then '' else ',') + M.Groups[1].Value;
end;

function IdxOf(const pList, pItem: string): Integer;
begin
  Result:= -1;
  var L: TArray<string>:= pList.Split([',']);
  for var I: Integer:= 0 to High(L) do
    if L[I] = pItem then
      Exit(I);
end;

function StdOutOf(pFx: TT4e9Fx; const pArgs: array of string): string;
begin
  pFx.OutOnly:= True;
  Result:= pFx.Run(pArgs).Out;
end;

function PlanOf(pFx: TT4e9Fx; const pP: TFcProj): string;
begin
  Result:= StdOutOf(pFx, ['cycles', '--plan', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
end;

function FirstJson(const pText: string): TJSONValue;  // dl:ok duplicate-code@491b -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var T: string:= pText.Trim;
  var A: Integer:= T.IndexOf('{');
  var B: Integer:= T.LastIndexOf('}');
  Result:= nil;
  if T.StartsWith('[') then
    Result:= TJSONObject.ParseJSONValue(T)
  else if (A >= 0) and (B > A) then
    Result:= TJSONObject.ParseJSONValue(T.Substring(A, B - A + 1));
end;

// the chosen fp3a -> fp3b edge of `cycles --causes --format json`: chosen and final_order holds the unchanged line
function EdgeOk(const pJson: string): Boolean;
begin
  Result:= False;
  var J: TJSONValue:= FirstJson(pJson);
  if J = nil then
    Exit;
  try
    var Items: TArray<TJSONValue>:= [];
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        Items:= Items + [E]
    else
      Items:= [J];
    for var It: TJSONValue in Items do
    begin
      var Edges: TJSONValue:= It.FindValue('fix.edges');
      if Edges is TJSONArray then
        for var Ed: TJSONValue in TJSONArray(Edges) do
          if (C4Str(Ed, 'from') = 'fp3a') and (C4Str(Ed, 'to') = 'fp3b') then
            Exit(C4IsTrue(Ed, 'chosen') and C4Str(Ed, 'final_order').Contains(UNCHANGED));
    end;
  finally
    J.Free;
  end;
end;

// the runner's Run-Fix: refusal kinds / reasons of cycles[].refusals[] and refusals[]
procedure FixOf(const pOut: string; out pKinds: Integer; out pReasons: string);

  procedure Collect(pArr: TJSONValue);
  begin
    if pArr is TJSONArray then
      for var X: TJSONValue in TJSONArray(pArr) do
      begin
        Inc(pKinds);
        pReasons:= pReasons + C4Str(X, 'kind') + ': ' + C4Str(X, 'reason') + ' || ';
      end;
  end;

begin
  pKinds:= 0;
  pReasons:= '';
  var J: TJSONValue:= FirstJson(pOut);  // dl:ok duplicate-code@c94d -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  if J = nil then
    Exit;
  try
    var Roots: TArray<TJSONValue>:= [];
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        Roots:= Roots + [E]
    else
      Roots:= [J];
    for var R: TJSONValue in Roots do
    begin
      var Cyc: TJSONValue:= R.FindValue('cycles');
      if Cyc is TJSONArray then
        for var C: TJSONValue in TJSONArray(Cyc) do
          Collect(C.FindValue('refusals'));
      Collect(R.FindValue('refusals'));
    end;
  finally
    J.Free;
  end;
end;

// One consumer-first case: plan, JSON, apply through the compile gate, build both, run both, compare.
procedure ConsumerFirst(pFx: TT4e9Fx; pRec: TC4Rec; const pTag: string; pTwoUnit: Boolean);
begin
  var Order: TArray<string>:= ['FP3B', 'FP3A', 'FP3C'];
  var P: TFcProj:= NewProj(pFx, pTag, Order, pTwoUnit, True);
  var Plan: string:= PlanOf(pFx, P);
  pRec.Add(CfId(pTag, 1), C4Rx(Plan, CUT_RX) and not C4Rx(Plan, 'refused: finalization-order'), Plan);
  pRec.Add(CfId(pTag, 2), Plan.Contains(UNCHANGED) and Plan.Contains('in `FinP3.dpr`'), Plan);
  var Js: string:= StdOutOf(pFx, ['cycles', '--causes', '--format', 'json', '--project', P.Dproj, '--db', P.Db, '--library-db', 'none']);
  pRec.Add(CfId(pTag, 3), EdgeOk(Js), Js);  // dl:ok magic-literal@899d -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Base: TFcProj:= NewProj(pFx, pTag + 'base', Order, pTwoUnit, False);
  var Errs: string;
  var B0: Boolean:= Built(Base, pTag + 'base.bat', Errs);
  pRec.Add(CfId(pTag, 4), B0, Errs);  // dl:ok magic-literal@9fd8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Out0: string:= RunProgram(Base);
  var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--apply', '--build-timeout', BUILD_TIMEOUT_S.ToString,
    '--project', P.Dproj, '--db', P.Db, '--library-db', 'none', '--format', 'json'], pFx.Work);
  var Kinds: Integer;
  var Reasons: string;
  FixOf(R.StdOut, Kinds, Reasons);
  pRec.Add(CfId(pTag, 5), (R.ExitCode = 0) and (Kinds = 0), Format('exit=%d refusals=%d %s', [R.ExitCode, Kinds, Reasons]));  // dl:ok magic-literal@62b1 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var B1: Boolean:= Built(P, pTag + '.bat', Errs);
  var Leaf: TArray<string>:= [];
  for var F: string in TDirectory.GetFiles(P.Root, 'FP3B.*.pas') do
    Leaf:= Leaf + [TPath.GetFileNameWithoutExtension(F)];
  var AUses: TArray<string>:= UsesOf(TPath.Combine(P.Root, 'FP3A.pas'));
  var Applied: Boolean:= B1 and (Length(Leaf) = 1) and not (' ' + string.Join(' ', AUses) + ' ').Contains(' FP3B ') and
    (' ' + string.Join(' ', AUses) + ' ').Contains(' ' + Leaf[0] + ' ');
  pRec.Add(CfId(pTag, 6), Applied, 'leaf [' + string.Join(',', Leaf) + '] FP3A uses [' + string.Join(',', AUses) + '] ' + Errs);  // dl:ok magic-literal@bb82 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Out1: string:= RunProgram(P);
  var I0: string:= WordLines(Out0, 'init');
  var I1: string:= WordLines(Out1, 'init');
  var F0: string:= WordLines(Out0, 'fin');
  var F1: string:= WordLines(Out1, 'fin');
  pRec.Add(CfId(pTag, 7), (Length(Leaf) = 1) and (I0 <> '') and (I0 = I1) and (F0 = F1) and (IdxOf(I0, 'FP3A') < IdxOf(I0, 'FP3B')),  // dl:ok magic-literal@9d38 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Format('init [%s] = [%s], fin [%s] = [%s]; before=[%s] after=[%s]', [I1, I0, F1, F0, Out0, Out1]));
  pRec.Add(CfId(pTag, 8), B1 and (Length(Leaf) = 1) and (Out0 <> '<no exe>') and (Out1 = Out0) and  // dl:ok magic-literal@1c90 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    C4Rx(Out0, '(?m)\[b\] a stopped name=\r?$'), Format('before=[%s] after=[%s]', [Out0, Out1]));
end;

procedure TDLT4e9FincutTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9fincut');
  try
    try
      ConsumerFirst(Fx, FRec, 'a', False);
      ConsumerFirst(Fx, FRec, 'b', True);
      var P: TFcProj:= NewProj(Fx, 'c', ['FP3A', 'FP3B', 'FP3C'], True, True);
      var Plan: string:= PlanOf(Fx, P);
      var M: TMatch:= TRegEx.Match(Plan, REFUSED_RX);
      FRec.Add(C_C1, M.Success and M.Groups[1].Value.Contains('and after the cut `FP3B` is finalized first'), Plan);
      FRec.Add(C_C2, not Plan.Contains(UNCHANGED), Plan);
      P:= NewProj(Fx, 'd', ['FP3B', 'FP3A', 'FP3C'], False, False);
      EditText(TPath.Combine(P.Root, 'FP3C.pas'), 'uses'#10'  FP3B;', 'uses'#10'  {$IFDEF MSWINDOWS}'#10'  FP3B'#10'  {$ENDIF}'#10'  ;');
      Fx.IndexProj(P.Dproj, P.Db, ['--library-db', 'none']);
      var IfLine: Integer:= 0;
      var Lines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(P.Root, 'FP3C.pas'));
      for var I: Integer:= 0 to High(Lines) do
        if Lines[I] = '  {$IFDEF MSWINDOWS}' then
          IfLine:= I + 1;
      Plan:= PlanOf(Fx, P);
      M:= TRegEx.Match(Plan, REFUSED_RX);
      FRec.Add(C_D1, M.Success and M.Groups[1].Value.Contains('conditional uses entry (`FP3C.pas:' + IfLine.ToString + '`)'), Plan);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9FincutTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9FincutTest.TT4e9FincutCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9FincutCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9FincutTest);

end.