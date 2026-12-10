unit DLT.T4e6.CyclefixInitorderProofDcc;

/// <summary>Twin of run_cyclefix_initorder_proof_dcc.ps1: `cycles --plan` / `--fix` prove the init order of a routine-call
/// inversion from the program's uses order (fixture tests\fixtures\cyclefix\initp3) instead of refusing `init-order`
/// outright. M: six programs (+ the nil-pointer control) are built and run and their init order must equal the documented
/// model; A: IP3A first is planned, applied through the compile gate and prints the same output; G: the init-order-hazard
/// safety net after a .dpr swap; B/C/D/E: the refusals.</summary>
/// <remarks>FIXDCC + ENGDCC: every msbuild runs through TT4e6.GatedBat with the runner's exact lines (cd + msbuild
/// /p:Platform=Win64 /v:minimal) in a TT4e6Fx scratch copy; `cycles --fix --apply` (the engine's own compile gate) runs the
/// engine exe through TT4eDcc.GatedRun; index / plan / causes / lint-all run in process (TT4e6Fx.Run) on scratch DBs. Check
/// names that embed run values (m.order, m.ptr, a.2, b.*, d.1) get stable ids; the values go to the detail.
/// 35 checks -> 35 tests (M 16, A 8, G 3, B 2, C 1, D 2, E 3). Only -Phase all is twinned. A SKIP of the runner (no rsvars.bat)
/// passes every test with its SKIP text; an exception (a patch anchor not found) records the rest as not reached.
/// Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_initorder_proof_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixInitorderProofDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs every phase of the runner once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixInitorderProofDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e6.Common;

type
  /// <summary>A fixture patch anchor was not found (the runner throws and stops).</summary>
  EIP3Patch = class(Exception);

  /// <summary>One project copy.</summary>
  TIP3Proj = record
    Root, Dproj, Db, Name: string;
  end;

  /// <summary>Invoke-Build's result.</summary>
  TIP3Build = record
    Ok: Boolean;
    Errors: string;
  end;

  /// <summary>Run-Fix's result.</summary>
  TIP3Fix = record
    ExitCode: Integer;
    KindCount: Integer;
    Kinds, Reasons: string;
  end;

  /// <summary>A patch applied to a fresh copy before indexing.</summary>
  TIP3Patch = reference to procedure(const pRoot: string);

  /// <summary>The runner's script state: the scratch fixture, the project counter, parsed JSON kept alive.</summary>
  TIP3Ctx = class
  strict private
    FFx: TT4e6Fx;
    FN: Integer;
    FKeep: TObjectList<TJSONValue>;
  public
    constructor Create(pFx: TT4e6Fx);
    destructor Destroy; override;
    function NewProj(const pOrder: TArray<string>; const pPatch: TIP3Patch; pNoIndex: Boolean): TIP3Proj;
    procedure Index(const pP: TIP3Proj);
    function Build(const pP: TIP3Proj): TIP3Build;
    function Prog(const pP: TIP3Proj): string;
    function Plan(const pP: TIP3Proj; pNoProject: Boolean = False): string;
    function Causes(const pP: TIP3Proj): TJSONValue;
    function RunFix(const pP: TIP3Proj; const pExtra: array of string): TIP3Fix;
    function Hazard(const pP: TIP3Proj): TArray<TJSONObject>;
    property Fx: TT4e6Fx read FFx;
  end;

const
  FIXTURE = 'tests\fixtures\cyclefix\initp3';
  DPR = 'InitP3';
  UNITS: array[0..2] of string = ('IP3A', 'IP3B', 'IP3C');
  HOOK = 'IP3Hook';
  NO_EXE = '<no exe>';
  BUILD_TIMEOUT = '1800';
  CUTS: array[0..1] of Boolean = (False, True);
  B_FIRSTS: array[0..1] of string = ('IP3B', 'IP3C');
  REFUSED_RX = '(?m)^- `ip3a -> ip3b`:.*?`IP3BWrite` \(procedure\): refused: init-order -- (.*)$';
  CUT_RX = '(?m)^- `ip3a -> ip3b`: recipe: routine-call inversion -- \*\*cut by this plan\*\*';
  C_PC = 'm.pc without the assignment the run prints "pointer nil" (the run tells nil from assigned)';
  C_A1 = 'a.1 the plan cuts ip3a -> ip3b by routine-call inversion';
  C_A2 = 'a.2 the step carries the proof line with the run''s positions';
  C_A3 = 'a.3 the plan is mechanical (Fix it block, no init-order refusal)';
  C_A4 = 'a.4 JSON: the chosen edge carries init_order with the proof line';
  C_A5 = 'a.5 the untouched copy builds';
  C_A6 = 'a.6 --fix --apply: exit 0, no refusal (compile gate passed)';
  C_A7 = 'a.7 the applied copy builds (independent msbuild)';
  C_A8 = 'a.8 stdout byte-identical to the untouched build (the pointer was assigned in time)';
  C_G1 = 'g.1 init-order-hazard is silent on the applied program as ordered (B first)';
  C_G2 = 'g.2 after the swap (IP3C first) init-order-hazard reports the pointer read in IP3A''s initialization';
  C_G3 = 'g.3 (the run agrees) the swapped program calls the nil pointer: its output differs';
  C_C1 = 'c.1 ip3a -> ip3b refused: "whatever the .dpr order"';
  C_D1 = 'd.1 refused: the order depends on a conditional uses entry (IP3C.pas:<line>)';
  C_D2 = 'd.2 no .dpr in the index: refused "no program"';
  C_E1 = 'e.1 predicted Part B: init-order kept, "re-checked against the program order once Part A is applied"';
  C_E2 = 'e.2 Part A applied (exit 0)';
  C_E3 = 'e.3 after Part A + reindex the same edge is planned with the proof line';

function BoolText(pB: Boolean): string;
begin
  Result:= (if pB then 'True' else 'False');
end;

function IdBuild(const pFirst: string; pCut: Boolean): string;
begin
  Result:= 'm.build ' + pFirst + ' first, cut=' + BoolText(pCut);
end;

function IdOrder(const pFirst: string; pCut: Boolean): string;
begin
  Result:= 'm.order ' + pFirst + ' first, cut=' + BoolText(pCut) + ': run = model';
end;

function IdPtr(const pFirst: string): string;
begin
  Result:= 'm.ptr ' + pFirst + ' first: pointer assigned iff IP3B is before IP3A in the model';
end;

function IdB(const pFirst: string): string;
begin
  Result:= 'b.' + pFirst + ' first: init-order refused, text names .dpr + positions + the entry to reorder';
end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var F: string in UNITS do
    for var Cut: Boolean in CUTS do
    begin
      Result:= Result + [IdBuild(F, Cut), IdOrder(F, Cut)];
      if Cut then
        Result:= Result + [IdPtr(F)];  // dl:ok effect-free-in-loop-invariant@3d7e -- REVIEWED 2026-12-08 DTEST4E-LINT: test loop mirrors the runner; one call per iteration is the scenario
    end;
  Result:= Result + [C_PC, C_A1, C_A2, C_A3, C_A4, C_A5, C_A6, C_A7, C_A8, C_G1, C_G2, C_G3, IdB('IP3B'), IdB('IP3C'), C_C1,
    C_D1, C_D2, C_E1, C_E2, C_E3];
end;

/// <summary>PowerShell -match: case-insensitive, line ends normalised to LF.</summary>
function MatchI(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText.Replace(#13#10, #10), pRx, [roIgnoreCase]);
end;

/// <summary>[regex]::Match (case-sensitive) on LF-normalised text.</summary>
function RxMatch(const pText, pRx: string): TMatch;
begin
  Result:= TRegEx.Match(pText.Replace(#13#10, #10), pRx);
end;

function Crlf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10).Replace(#10, #13#10);
end;

/// <summary>Edit-Text: replaces one anchor (LF written as CRLF); raises when the anchor is missing.</summary>
procedure EditText(const pPath, pFrom, pTo: string);
begin
  var T: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  var F: string:= Crlf(pFrom);
  if not T.Contains(F) then
    raise EIP3Patch.Create('patch anchor not found in ' + pPath + ': ' + pFrom);
  TFile.WriteAllText(pPath, T.Replace(F, Crlf(pTo)), TEncoding.ASCII);
end;

/// <summary>Set-DprOrder: the .dpr uses list in the given unit order.</summary>
procedure SetDprOrder(const pRoot: string; const pOrder: TArray<string>);  // dl:ok duplicate-code@22c8 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var DprPath: string:= TPath.Combine(pRoot, DPR + '.dpr');
  var T: string:= TFile.ReadAllText(DprPath, TEncoding.ASCII);
  var L: TArray<string>:= [];
  for var U: string in pOrder do
    L:= L + ['  ' + U + ' in ''' + U + '.pas'''];
  T:= TRegEx.Replace(T, '(?s)uses\r\n.*?;\r\n', 'uses'#13#10 + string.Join(','#13#10, L) + ';'#13#10);
  TFile.WriteAllText(DprPath, T, TEncoding.ASCII);
end;

/// <summary>Get-UsesOf: the uses entries of one source file, interface first, then implementation.</summary>
function UsesOf(const pPath: string): TArray<string>;  // dl:ok duplicate-code@324c -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= [];
  var T: string:= TRegEx.Replace(TFile.ReadAllText(pPath, TEncoding.ASCII).Replace(#13#10, #10), '(?m)//.*$', '');
  for var Part: string in TRegEx.Split(T, '(?im)^\s*implementation\s*$') do
  begin
    var M: TMatch:= TRegEx.Match(Part, '(?is)\buses\s+([^;]+);');
    if M.Success then
      for var E: string in M.Groups[1].Value.Split([',']) do
      begin
        var N: string:= TRegEx.Split(E, '\s+in\s+', [roIgnoreCase])[0].Trim;
        if N <> '' then
          Result:= Result + [N];
      end;
  end;
end;

/// <summary>Get-ModelOrder: depth-first post-order from the .dpr uses list; a unit being visited is skipped.</summary>
function ModelOrder(const pRoot: string): TArray<string>;
var
  Order: TArray<string>;
  Seen: TStringList;

  procedure Visit(const pU: string);
  begin
    var F: string:= TPath.Combine(pRoot, pU + '.pas');
    if (Seen.IndexOf(pU) >= 0) or not TFile.Exists(F) then
      Exit;
    Seen.Add(pU);
    for var D: string in UsesOf(F) do
      Visit(D);
    Order:= Order + [pU];
  end;

begin
  Order:= [];
  Seen:= TStringList.Create;
  try
    Seen.CaseSensitive:= False;
    for var R: string in UsesOf(TPath.Combine(pRoot, DPR + '.dpr')) do
      Visit(R);
  finally
    Seen.Free;
  end;
  Result:= Order;
end;

function IndexOfExact(const pList: TArray<string>; const pItem: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pList) do
    if pList[I] = pItem then
      Exit(I);
end;

function ModelPos(const pRoot, pUnit: string): Integer;
begin
  Result:= IndexOfExact(ModelOrder(pRoot), pUnit) + 1;
end;

/// <summary>Set-HandCut: a leaf holds the pointer, IP3B assigns it first in its initialization, IP3A calls through it.</summary>
procedure SetHandCut(const pRoot: string; pNoAssign: Boolean);  // dl:ok boolean-flag-parameter@6403 -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports
begin
  TFile.WriteAllText(TPath.Combine(pRoot, HOOK + '.pas'), Crlf('unit IP3Hook;'#10#10'interface'#10#10'var'#10 +
    '  IP3BWritePtr: procedure(const pText: string);'#10#10'implementation'#10#10'end.'#10), TEncoding.ASCII);
  EditText(TPath.Combine(pRoot, 'IP3A.pas'), 'uses'#10'  IP3C, IP3B;', 'uses'#10'  IP3C, IP3Hook;');
  EditText(TPath.Combine(pRoot, 'IP3A.pas'), '  IP3BWrite(''a started'');',
    '  if Assigned(IP3BWritePtr) then IP3BWritePtr(''a started'') else Writeln(''[a] pointer nil'');');
  EditText(TPath.Combine(pRoot, 'IP3B.pas'), 'uses'#10'  IP3A;', 'uses'#10'  IP3A, IP3Hook;');
  if not pNoAssign then
    EditText(TPath.Combine(pRoot, 'IP3B.pas'), 'initialization'#10'  Writeln(''init IP3B'');',
      'initialization'#10'  IP3BWritePtr:= IP3BWrite;'#10'  Writeln(''init IP3B'');');
end;

function InitLines(const pOut: string): string;
begin
  var L: TArray<string>:= [];
  for var M: TMatch in TRegEx.Matches(pOut.Replace(#13#10, #10), '(?m)^init (\w+)') do
    L:= L + [M.Groups[1].Value];
  Result:= string.Join(',', L);
end;

/// <summary>"$x" of a JSON value: a string's text, '' for null / absent, else its JSON.</summary>
function StrOf(pV: TJSONValue): string;
begin
  if (pV = nil) or (pV is TJSONNull) then
    Result:= ''
  else if pV is TJSONString then
    Result:= TJSONString(pV).Value
  else
    Result:= pV.ToJSON;
end;

/// <summary>PowerShell truthiness of a JSON value.</summary>
function Truthy(pV: TJSONValue): Boolean;
begin
  if (pV = nil) or (pV is TJSONNull) or (pV is TJSONFalse) then
    Exit(False);
  if pV is TJSONString then
    Exit(TJSONString(pV).Value <> '');
  if pV is TJSONNumber then
    Exit(TJSONNumber(pV).AsDouble <> 0);
  Result:= True;
end;

function Items(pJ: TJSONValue): TArray<TJSONValue>;
begin
  Result:= [];
  if pJ is TJSONArray then
    for var V: TJSONValue in TJSONArray(pJ) do
      Result:= Result + [V]
  else if pJ <> nil then
    Result:= [pJ];
end;

function Member(pJ: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= (if pJ is TJSONObject then TJSONObject(pJ).Values[pName] else nil);
end;

{ TIP3Ctx }

constructor TIP3Ctx.Create(pFx: TT4e6Fx);
begin
  inherited Create;
  FFx:= pFx;
  FKeep:= TObjectList<TJSONValue>.Create(True);
end;

destructor TIP3Ctx.Destroy;
begin
  FKeep.Free;
  inherited Destroy;
end;

function TIP3Ctx.NewProj(const pOrder: TArray<string>; const pPatch: TIP3Patch; pNoIndex: Boolean): TIP3Proj;  // dl:ok boolean-flag-parameter@d960, duplicate-code@d960 -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports; REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Inc(FN);
  Result.Root:= FFx.P('p' + FN.ToString);
  TDirectory.CreateDirectory(Result.Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') or SameText(Ext, '.inc') then
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  end;
  if Length(pOrder) > 0 then
    SetDprOrder(Result.Root, pOrder);
  if Assigned(pPatch) then
    pPatch(Result.Root);
  Result.Db:= Result.Root + '.sqlite';
  Result.Dproj:= TPath.Combine(Result.Root, DPR + '.dproj');
  Result.Name:= DPR;
  if not pNoIndex then
    Index(Result);
end;

procedure TIP3Ctx.Index(const pP: TIP3Proj);
begin
  FFx.Run(['index', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
end;

function TIP3Ctx.Build(const pP: TIP3Proj): TIP3Build;  // dl:ok duplicate-code@5ae2 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var R: TDLProcResult:= TT4e6.GatedBat(FFx.Work, ['cd /d "' + pP.Root + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pP.Dproj + '"']);
  var Text: string:= R.Both.Replace(#13#10, #10);
  var Errs: TStringList:= TStringList.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$') do
      if Errs.IndexOf(M.Value.Trim) < 0 then
        Errs.Add(M.Value.Trim);
    Result.Ok:= MatchI(Text, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
    Result.Errors:= string.Join(' | ', Errs.ToStringArray);
  finally
    Errs.Free;
  end;
end;

function TIP3Ctx.Prog(const pP: TIP3Proj): string;  // dl:ok method-could-be-static@85da -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var Exe: string:= TPath.Combine(pP.Root, 'Win64\Debug\' + pP.Name + '.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function TIP3Ctx.Plan(const pP: TIP3Proj; pNoProject: Boolean): string;  // dl:ok boolean-flag-parameter@694f -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports
begin
  var A: TArray<string>:= ['cycles', '--plan', '--db', pP.Db, '--library-db', 'none'];
  if not pNoProject then
    A:= A + ['--project', pP.Dproj];
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(A).Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function TIP3Ctx.Causes(const pP: TIP3Proj): TJSONValue;  // dl:ok duplicate-code@8e05 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  FFx.OutOnly:= True;
  try
    var O: string:= FFx.Run(['cycles', '--causes', '--format', 'json', '--project', pP.Dproj, '--db', pP.Db, '--library-db',
      'none']).Out;
    Result:= TJSONValue.ParseJSONValue(O.Trim);
  finally
    FFx.OutOnly:= False;
  end;
  if Result <> nil then
    FKeep.Add(Result);
end;

function TIP3Ctx.RunFix(const pP: TIP3Proj; const pExtra: array of string): TIP3Fix;  // dl:ok duplicate-code@1a87 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', BUILD_TIMEOUT, '--project', pP.Dproj, '--db', pP.Db,
    '--library-db', 'none', '--format', 'json'];
  for var X: string in pExtra do
    A:= A + [X];
  var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, FFx.Work);
  Result.ExitCode:= R.ExitCode;
  var K: TArray<string>:= [];
  var Rs: TArray<string>:= [];
  var J: TJSONValue:= TJSONValue.ParseJSONValue(R.StdOut.Trim);
  try
    for var Doc: TJSONValue in Items(J) do
    begin
      var All: TArray<TJSONValue>:= [];
      for var C: TJSONValue in Items(Member(Doc, 'cycles')) do
        All:= All + Items(Member(C, 'refusals'));
      All:= All + Items(Member(Doc, 'refusals'));
      for var X: TJSONValue in All do
        if Truthy(X) then
        begin
          K:= K + [StrOf(Member(X, 'kind'))];
          Rs:= Rs + [StrOf(Member(X, 'kind')) + ': ' + StrOf(Member(X, 'reason'))];
        end;
    end;
  finally
    J.Free;
  end;
  Result.KindCount:= Length(K);
  Result.Kinds:= string.Join(',', K);
  Result.Reasons:= string.Join(' || ', Rs);
end;

function TIP3Ctx.Hazard(const pP: TIP3Proj): TArray<TJSONObject>;
begin
  Result:= [];
  Index(pP);
  FFx.OutOnly:= True;
  var O: string;
  try
    O:= FFx.Run(['lint-all', '--db', pP.Db, '--rule', 'init-order-hazard', '--json']).Out;
  finally
    FFx.OutOnly:= False;
  end;
  var J: TJSONValue:= TJSONValue.ParseJSONValue(O.Trim);
  if J = nil then
    Exit;
  FKeep.Add(J);
  for var V: TJSONValue in Items(J) do
    for var W: TJSONValue in Items(V) do
      if (W is TJSONObject) and SameText(StrOf(Member(W, 'rule')), 'init-order-hazard') then
        Result:= Result + [TJSONObject(W)];
end;

function JoinJson(const pList: TArray<TJSONObject>): string;
begin
  var L: TArray<string>:= [];
  for var O: TJSONObject in pList do
    L:= L + [O.ToJSON];
  Result:= '[' + string.Join(',', L) + ']';
end;

procedure TDLT4e6CyclefixInitorderProofDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6initproof');
  var Ctx: TIP3Ctx:= TIP3Ctx.Create(Fx);
  try
    try
      // M: the order model, compiled and run
      for var First: string in UNITS do
      begin
        var Order: TArray<string>:= [First];
        for var U: string in UNITS do
          if U <> First then
            Order:= Order + [U];
        for var Cut: Boolean in CUTS do
        begin
          var LCut: Boolean:= Cut;
          var LOrder: TArray<string>:= Order;
          var PM: TIP3Proj:= Ctx.NewProj(Order,
            procedure(const pRoot: string)
            begin
              if LCut then
              begin
                SetHandCut(pRoot, False);
                SetDprOrder(pRoot, LOrder + [HOOK]);
              end;
            end, True);
          var B: TIP3Build:= Ctx.Build(PM);
          FRec.Add(IdBuild(First, Cut), B.Ok, B.Errors);
          var Out: string:= Ctx.Prog(PM);
          var Seen: string:= InitLines(Out);
          var ModelL: TArray<string>:= [];
          for var U: string in ModelOrder(PM.Root) do
            if not SameText(U, HOOK) then
              ModelL:= ModelL + [U];
          var Model: string:= string.Join(',', ModelL);
          var Ptr: string:= (if not Cut then '-' else if MatchI(Out, '\[b\] a started') then 'assigned'
            else if MatchI(Out, 'pointer nil') then 'nil' else '?');
          FRec.Add(IdOrder(First, Cut), (Seen <> '') and SameText(Seen, Model), 'run [' + Seen + '] model [' + Model + '] ' + Out);
          if Cut then
          begin
            var BBefore: Boolean:= IndexOfExact(ModelL, 'IP3B') < IndexOfExact(ModelL, 'IP3A');
            FRec.Add(IdPtr(First), (Ptr = 'assigned') = BBefore, 'pointer ' + Ptr + ' IP3B before IP3A=' + BoolText(BBefore) + ' ' + Out);
          end;
        end;
      end;
      var Pc: TIP3Proj:= Ctx.NewProj(['IP3A', 'IP3B', 'IP3C'],
        procedure(const pRoot: string)
        begin
          SetHandCut(pRoot, True);
          SetDprOrder(pRoot, ['IP3A', 'IP3B', 'IP3C', HOOK]);
        end, True);
      Ctx.Build(Pc);
      FRec.Add(C_PC, MatchI(Ctx.Prog(Pc), 'pointer nil'));

      // A: IP3A first: proved, planned, applied, compiled, same output
      var P: TIP3Proj:= Ctx.NewProj(['IP3A', 'IP3B', 'IP3C'], nil, False);  // dl:ok duplicate-code@8c12 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
      var Plan: string:= Ctx.Plan(P);
      var Pa: Integer:= ModelPos(P.Root, 'IP3A');
      var Pb: Integer:= ModelPos(P.Root, 'IP3B');
      FRec.Add(C_A1, MatchI(Plan, CUT_RX), Plan);
      var Want: string:= Format('init order: `IP3B` initializes before `IP3A` in `InitP3.dpr` (position %d before %d; ' +
        '`IP3A` reaches `IP3B` through `IP3C`)', [Pb, Pa]);  // dl:ok duplicate-code@6357 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
      FRec.Add(C_A2, Plan.Contains('- ' + Want), Format('positions %d before %d: ', [Pb, Pa]) + Plan);
      FRec.Add(C_A3, MatchI(Plan, 'Fix it \(mechanical') and not MatchI(Plan, 'refused: init-order'), Plan);
      var J: TJSONValue:= Ctx.Causes(P);
      var Edge: TJSONValue:= nil;
      for var Doc: TJSONValue in Items(J) do
        for var Ed: TJSONValue in Items(Member(Member(Doc, 'fix'), 'edges')) do
          if (Edge = nil) and SameText(StrOf(Member(Ed, 'from')), 'ip3a') and SameText(StrOf(Member(Ed, 'to')), 'ip3b') then
            Edge:= Ed;
      FRec.Add(C_A4, (Edge <> nil) and Truthy(Member(Edge, 'chosen')) and StrOf(Member(Edge, 'init_order')).StartsWith(Want),  // dl:ok duplicate-code@b745 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
        (if J = nil then 'null' else J.ToJSON));
      var Base: TIP3Proj:= Ctx.NewProj(['IP3A', 'IP3B', 'IP3C'], nil, True);
      var B0: TIP3Build:= Ctx.Build(Base);
      FRec.Add(C_A5, B0.Ok, B0.Errors);
      var Out0: string:= Ctx.Prog(Base);
      var A: TIP3Fix:= Ctx.RunFix(P, ['--apply']);
      FRec.Add(C_A6, (A.ExitCode = 0) and (A.KindCount = 0), 'exit=' + A.ExitCode.ToString + ' kinds=' + A.Kinds + ' ' + A.Reasons);
      var B1: TIP3Build:= Ctx.Build(P);
      FRec.Add(C_A7, B1.Ok, B1.Errors);
      var Out1: string:= Ctx.Prog(P);
      FRec.Add(C_A8, (Out0 <> NO_EXE) and (Out1 = Out0) and MatchI(Out0, '\[b\] a started'),
        'before=[' + Out0 + '] after=[' + Out1 + ']');

      // G: safety net, the applied program with the .dpr order reversed
      var H0: TArray<TJSONObject>:= Ctx.Hazard(P);
      FRec.Add(C_G1, Length(H0) = 0, JoinJson(H0));
      var DprPath: string:= TPath.Combine(P.Root, DPR + '.dpr');
      var Dt: string:= TFile.ReadAllText(DprPath, TEncoding.ASCII);
      TFile.WriteAllText(DprPath, TRegEx.Replace(Dt, '(?s)uses\r\n.*?;\r\n', 'uses'#13#10'  IP3C in ''IP3C.pas'','#13#10 +
        '  IP3A in ''IP3A.pas'','#13#10'  IP3B in ''IP3B.pas'','#13#10'  IP3B.Untangle in ''IP3B.Untangle.pas'';'#13#10),
        TEncoding.ASCII);
      var H1: TArray<TJSONObject>:= Ctx.Hazard(P);
      var Hits: Integer:= 0;
      for var H: TJSONObject in H1 do
        if MatchI(StrOf(H.Values['file_path']), 'IP3A\.pas$') and MatchI(StrOf(H.Values['message']), 'IP3BWritePtr') then
          Inc(Hits);
      FRec.Add(C_G2, Hits >= 1, JoinJson(H1));
      Ctx.Build(P);
      FRec.Add(C_G3, Ctx.Prog(P) <> Out0);

      // B: the other two orders refuse, naming both positions and the .dpr
      for var First: string in B_FIRSTS do
      begin
        var Order: TArray<string>:= [First];
        for var U: string in UNITS do
          if U <> First then
            Order:= Order + [U];
        P:= Ctx.NewProj(Order, nil, False);
        Plan:= Ctx.Plan(P);
        Pa:= ModelPos(P.Root, 'IP3A');
        Pb:= ModelPos(P.Root, 'IP3B');
        var M: TMatch:= RxMatch(Plan, REFUSED_RX);
        Want:= Format('in `InitP3.dpr` `IP3A` (position %d) initializes before `IP3B` (position %d): list `IP3A` before `%s` ' +
          'in the .dpr, or cut another edge', [Pa, Pb, First]);
        FRec.Add(IdB(First), M.Success and M.Groups[1].Value.Contains(Want), Want + ' :: ' + Plan);
      end;

      // C: a two-unit cycle, never provable
      P:= Ctx.NewProj(['IP3A', 'IP3B', 'IP3C'],
        procedure(const pRoot: string)
        begin
          EditText(TPath.Combine(pRoot, 'IP3A.pas'), 'uses'#10'  IP3C, IP3B;', 'uses'#10'  IP3B;');
          EditText(TPath.Combine(pRoot, 'IP3A.pas'), '  GPing:= @IP3CPing;'#10, '');
          EditText(TPath.Combine(pRoot, 'IP3A.pas'), 'var'#10'  GPing: procedure;'#10#10, '');
        end, False);
      Plan:= Ctx.Plan(P);
      var MC: TMatch:= RxMatch(Plan, REFUSED_RX);
      FRec.Add(C_C1, MC.Success and MC.Groups[1].Value.Contains('after the cut `IP3B` still uses `IP3A` and `IP3A` no longer ' +
        'reaches `IP3B`, so `IP3A` initializes first whatever the .dpr order'), Plan);

      // D: a conditional path entry; no program
      P:= Ctx.NewProj(['IP3A', 'IP3B', 'IP3C'],
        procedure(const pRoot: string)
        begin
          EditText(TPath.Combine(pRoot, 'IP3C.pas'), 'uses'#10'  IP3B;', 'uses'#10'  {$IFDEF MSWINDOWS}'#10'  IP3B'#10'  {$ENDIF}'#10'  ;');
        end, False);
      var IfLine: Integer:= IndexOfExact(TFile.ReadAllLines(TPath.Combine(P.Root, 'IP3C.pas')), '  {$IFDEF MSWINDOWS}') + 1;
      Plan:= Ctx.Plan(P);
      var MD: TMatch:= RxMatch(Plan, REFUSED_RX);
      FRec.Add(C_D1, MD.Success and MD.Groups[1].Value.Contains('conditional uses entry (`IP3C.pas:' + IfLine.ToString + '`)'),
        'IP3C.pas:' + IfLine.ToString + ' :: ' + Plan);
      P:= Ctx.NewProj([],
        procedure(const pRoot: string)
        begin
          TFile.Delete(TPath.Combine(pRoot, DPR + '.dpr'));
          TFile.Delete(TPath.Combine(pRoot, DPR + '.dproj'));
        end, True);
      Fx.Run(['index', P.Root, '--db', P.Db, '--library-db', 'none']);
      Plan:= Ctx.Plan(P, True);
      var MD2: TMatch:= RxMatch(Plan, REFUSED_RX);
      FRec.Add(C_D2, MD2.Success and MD2.Groups[1].Value.Contains('no program in this index'), Plan);

      // E: Part B predicted after Part A: re-checked, then planned
      P:= Ctx.NewProj(['IP3A', 'IP3B', 'IP3C'],
        procedure(const pRoot: string)
        begin
          EditText(TPath.Combine(pRoot, 'IP3A.pas'), 'interface'#10, 'interface'#10#10'uses'#10'  IP3C, IP3B;'#10);
          EditText(TPath.Combine(pRoot, 'IP3A.pas'), 'implementation'#10#10'uses'#10'  IP3C, IP3B;'#10, 'implementation'#10);
          EditText(TPath.Combine(pRoot, 'IP3B.pas'), 'interface'#10, 'interface'#10#10'uses'#10'  IP3A;'#10);
          EditText(TPath.Combine(pRoot, 'IP3B.pas'), 'implementation'#10#10'uses'#10'  IP3A;'#10, 'implementation'#10);
        end, False);
      Plan:= Ctx.Plan(P);
      var ME: TMatch:= RxMatch(Plan, REFUSED_RX);
      FRec.Add(C_E1, ME.Success and ME.Groups[1].Value.TrimRight.EndsWith('; re-checked against the program order once Part A is applied'), Plan);
      A:= Ctx.RunFix(P, ['--part', 'a', '--apply']);
      FRec.Add(C_E2, A.ExitCode = 0, 'exit=' + A.ExitCode.ToString + ' ' + A.Reasons);
      Ctx.Index(P);
      Plan:= Ctx.Plan(P);
      FRec.Add(C_E3, MatchI(Plan, CUT_RX) and Plan.Contains('- init order: `IP3B` initializes before `IP3A` in `InitP3.dpr`'), Plan);
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Ctx.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixInitorderProofDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixInitorderProofDccTest.TT4e6CyclefixInitorderProofDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixInitorderProofDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixInitorderProofDccTest);

end.
