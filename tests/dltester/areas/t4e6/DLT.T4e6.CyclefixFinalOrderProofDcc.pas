unit DLT.T4e6.CyclefixFinalOrderProofDcc;

/// <summary>Twin of run_cyclefix_final_order_proof_dcc.ps1: `cycles --plan` / `--fix` prove the FINALIZATION order of a
/// routine-call inversion from the program's uses order (fixture tests\fixtures\cyclefix\finp3) instead of refusing
/// `finalization-order`. M: six programs are built and run, their init order must equal the documented model, their
/// finalization order its exact reverse, FP3B's state alive at FP3A's finalization iff FP3B initializes first; A: FP3A first
/// is planned, applied through the compile gate, same output; G: the swapped .dpr shows the hazard; B/C/D/E: the other
/// orders and refusals; F/H: the metaclass hand-over and the constructor inversion.</summary>
/// <remarks>FIXDCC + ENGDCC: every msbuild runs through TT4e6.GatedBat with the runner's exact lines (cd + msbuild
/// /p:Platform=Win64 /v:minimal) in a TT4e6Fx scratch copy; `cycles --fix --apply` (the engine's own compile gate) runs the
/// engine exe through TT4eDcc.GatedRun; index / plan / causes run in process (TT4e6Fx.Run) on scratch DBs. Check names that
/// embed run values (m.init, m.fin, m.state, a.2, b.*, d.1, f.1, h.1) get stable ids; the values go to the detail.
/// 45 checks -> 45 tests (M 24, A 8, G 1, B 2, C 1, D 2, E 1, F 3, H 3). Only -Phase all is twinned. A SKIP of the runner
/// (no rsvars.bat) passes every test with its SKIP text; an exception (a patch anchor not found) records the rest as not
/// reached. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_final_order_proof_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixFinalOrderProofDccTest = class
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
    procedure TT4e6CyclefixFinalOrderProofDccCheck(const pId: string);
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
  EFP3Patch = class(Exception);

  /// <summary>One project copy.</summary>
  TFP3Proj = record
    Root, Dproj, Db, Name: string;
  end;

  /// <summary>Invoke-Build's result.</summary>
  TFP3Build = record
    Ok: Boolean;
    Errors: string;
  end;

  /// <summary>Run-Fix's result.</summary>
  TFP3Fix = record
    ExitCode: Integer;
    KindCount: Integer;
    Kinds, Reasons: string;
  end;

  /// <summary>A patch applied to a fresh copy before indexing.</summary>
  TFP3Patch = reference to procedure(const pRoot: string);

  /// <summary>One of the runner's $Variants (F metaclass hand-over, H constructor inversion).</summary>
  TFP3Variant = record
    Tag, Name, Recipe, Refused, OutRx: string;
    Patch: TFP3Patch;
  end;

  /// <summary>The runner's script state: the scratch fixture, the project counter, parsed JSON kept alive.</summary>
  TFP3Ctx = class
  strict private
    FFx: TT4e6Fx;
    FN: Integer;
    FKeep: TObjectList<TJSONValue>;
  public
    constructor Create(pFx: TT4e6Fx);
    destructor Destroy; override;
    function NewProj(const pOrder: TArray<string>; const pPatch: TFP3Patch; pNoIndex: Boolean): TFP3Proj;
    procedure Index(const pP: TFP3Proj);
    function Build(const pP: TFP3Proj): TFP3Build;
    function Prog(const pP: TFP3Proj): string;
    function Plan(const pP: TFP3Proj; pNoProject: Boolean = False): string;
    function Causes(const pP: TFP3Proj): TJSONValue;
    function RunFix(const pP: TFP3Proj; const pExtra: array of string): TFP3Fix;
  end;

const
  FIXTURE = 'tests\fixtures\cyclefix\finp3';
  DPR = 'FinP3';
  UNITS: array[0..2] of string = ('FP3A', 'FP3B', 'FP3C');
  HOOK = 'FP3Hook';
  NO_EXE = '<no exe>';
  BUILD_TIMEOUT = '1800';
  CUTS: array[0..1] of Boolean = (False, True);
  B_FIRSTS: array[0..1] of string = ('FP3B', 'FP3C');
  VARIANT_TAGS: array[0..1] of string = ('f', 'h');
  VARIANT_NAMES: array[0..1] of string = ('metaclass hand-over', 'constructor inversion');
  REFUSED_RX = '(?m)^- `fp3a -> fp3b`:.*?`FP3BReport` \(procedure\): refused: finalization-order -- (.*)$';
  CUT_RX = '(?m)^- `fp3a -> fp3b`: recipe: routine-call inversion -- \*\*cut by this plan\*\*';
  ORDER3 = 'finalization runs in the reverse order of initialization';
  C_A1 = 'a.1 the plan cuts fp3a -> fp3b by routine-call inversion';
  C_A2 = 'a.2 the step carries the finalization proof line with the run''s positions';
  C_A3 = 'a.3 the plan is mechanical (Fix it block, no finalization-order refusal)';
  C_A4 = 'a.4 JSON: the chosen edge carries final_order with the proof line, and no init_order';
  C_A5 = 'a.5 the untouched copy builds';
  C_A6 = 'a.6 --fix --apply: exit 0, no refusal (compile gate passed)';
  C_A7 = 'a.7 the applied copy builds (independent msbuild)';
  C_A8 = 'a.8 stdout byte-identical to the untouched build (FP3B alive at FP3A''s finalization)';
  C_G1 = 'g.1 the swapped program runs FP3A''s finalization after FP3B''s: the name is gone';
  C_C1 = 'c.1 fp3a -> fp3b refused: "after the cut `FP3B` is finalized first"';
  C_D1 = 'd.1 refused: the order depends on a conditional uses entry (FP3C.pas:<line>)';
  C_D2 = 'd.2 no .dpr in the index: refused "no program"';
  C_E1 = 'e.1 predicted Part B: finalization-order kept, "re-checked against the program order once Part A is applied"';

function BoolText(pB: Boolean): string;
begin
  Result:= (if pB then 'True' else 'False');
end;

function MId(const pKind, pFirst: string; pCut: Boolean): string;
begin
  Result:= 'm.' + pKind + ' ' + pFirst + ' first, cut=' + BoolText(pCut);
  if pKind = 'init' then  // dl:ok string-if-chain@7b39 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin mirrors the runner switch over names
    Result:= Result + ': run = model'
  else if pKind = 'fin' then
    Result:= Result + ': finalization is the exact reverse'
  else if pKind = 'state' then
    Result:= Result + ': FP3B alive at FP3A''s finalization iff FP3B initializes first';
end;

function IdB(const pFirst: string): string;
begin
  Result:= 'b.' + pFirst + ' first: planned (lane FINCUT), the step says the order is unchanged and names .dpr + positions';
end;

function VarIds(const pTag, pName: string): TArray<string>;
begin
  Result:= [pTag + '.1 FP3A first: ' + pName + ' planned with the finalization proof line',
    pTag + '.2 applied through the compile gate, builds, stdout byte-identical',
    pTag + '.3 FP3B first: FP3A already initializes first, planned with the unchanged-order line (1.52 B9a)'];
end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var F: string in UNITS do
    for var Cut: Boolean in CUTS do
      Result:= Result + [MId('build', F, Cut), MId('init', F, Cut), MId('fin', F, Cut), MId('state', F, Cut)];
  Result:= Result + [C_A1, C_A2, C_A3, C_A4, C_A5, C_A6, C_A7, C_A8, C_G1, IdB('FP3B'), IdB('FP3C'), C_C1, C_D1, C_D2, C_E1];
  for var I: Integer:= 0 to High(VARIANT_TAGS) do
    Result:= Result + VarIds(VARIANT_TAGS[I], VARIANT_NAMES[I]);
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
    raise EFP3Patch.Create('patch anchor not found in ' + pPath + ': ' + pFrom);
  TFile.WriteAllText(pPath, T.Replace(F, Crlf(pTo)), TEncoding.ASCII);
end;

/// <summary>Set-DprOrder: the .dpr uses list in the given unit order.</summary>
procedure SetDprOrder(const pRoot: string; const pOrder: TArray<string>);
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
function UsesOf(const pPath: string): TArray<string>;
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

/// <summary>Set-HandCut: a leaf holds the pointer, FP3B assigns it first in its initialization, FP3A calls through it.</summary>
procedure SetHandCut(const pRoot: string);
begin
  TFile.WriteAllText(TPath.Combine(pRoot, HOOK + '.pas'), Crlf('unit FP3Hook;'#10#10'interface'#10#10'var'#10 +
    '  FP3BReportPtr: procedure(const pText: string);'#10#10'implementation'#10#10'end.'#10), TEncoding.ASCII);
  EditText(TPath.Combine(pRoot, 'FP3A.pas'), 'uses'#10'  FP3C, FP3B;', 'uses'#10'  FP3C, FP3Hook;');
  EditText(TPath.Combine(pRoot, 'FP3A.pas'), '  FP3BReport(''a stopped'');', '  FP3BReportPtr(''a stopped'');');
  EditText(TPath.Combine(pRoot, 'FP3B.pas'), 'uses'#10'  FP3A;', 'uses'#10'  FP3A, FP3Hook;');
  EditText(TPath.Combine(pRoot, 'FP3B.pas'), 'initialization'#10'  GName:= ''alive'';',
    'initialization'#10'  FP3BReportPtr:= FP3BReport;'#10'  GName:= ''alive'';');
end;

/// <summary>Variant F (metaclass hand-over): FP3A's finalization passes TFP3Job of FP3B to FP3Forget of a fourth unit.</summary>
procedure SetMetaclassVariant(const pRoot: string);
begin
  TFile.WriteAllText(TPath.Combine(pRoot, 'FP3Reg.pas'), Crlf('unit FP3Reg;'#10#10'interface'#10#10 +
    'procedure FP3Forget(pClass: TClass);'#10#10'implementation'#10#10'procedure FP3Forget(pClass: TClass);'#10'begin'#10 +
    '  Writeln(''[reg] forget '', pClass.ClassName);'#10'end;'#10#10'end.'#10), TEncoding.ASCII);
  EditText(TPath.Combine(pRoot, 'FP3A.pas'), 'uses'#10'  FP3C, FP3B;', 'uses'#10'  FP3Reg, FP3C, FP3B;');
  EditText(TPath.Combine(pRoot, 'FP3A.pas'), '  FP3BReport(''a stopped'');', '  FP3Forget(TFP3Job);');
  EditText(TPath.Combine(pRoot, 'FP3B.pas'), 'interface'#10#10'///', 'interface'#10#10'type'#10 +
    '  /// <summary>A class FP3A passes as a value.</summary>'#10'  TFP3Job = class'#10'  public'#10 +
    '    /// <summary>Takes the address of FP3AValue.</summary>'#10'    procedure Kick;'#10'  end;'#10#10'///');
  EditText(TPath.Combine(pRoot, 'FP3B.pas'), 'procedure FP3BTick;'#10'begin',
    'procedure TFP3Job.Kick;'#10'begin'#10'  GValue:= @FP3AValue;'#10'end;'#10#10'procedure FP3BTick;'#10'begin');
  EditText(TPath.Combine(pRoot, DPR + '.dpr'), '  FP3C in ''FP3C.pas'';', '  FP3C in ''FP3C.pas'','#10'  FP3Reg in ''FP3Reg.pas'';');
  EditText(TPath.Combine(pRoot, DPR + '.dproj'), '<DCCReference Include="FP3C.pas"/>',
    '<DCCReference Include="FP3C.pas"/>'#10'        <DCCReference Include="FP3Reg.pas"/>');
end;

/// <summary>Variant H (constructor inversion): FP3AStop constructs TFP3Job of FP3B and calls a method printing FP3B's state.</summary>
procedure SetCtorVariant(const pRoot: string);
begin
  EditText(TPath.Combine(pRoot, 'FP3A.pas'), 'procedure FP3AStop;'#10'begin'#10'  FP3BReport(''a stopped'');'#10'end;',
    'procedure FP3AStop;'#10'var'#10'  J: TFP3Job;'#10'begin'#10'  J:= TFP3Job.Create;'#10'  J.Hello(''a stopped'');'#10 +
    '  J.Free;'#10'end;');
  EditText(TPath.Combine(pRoot, 'FP3B.pas'), 'interface'#10#10'///', 'interface'#10#10'type'#10 +
    '  /// <summary>A class FP3A constructs.</summary>'#10'  TFP3Job = class'#10'  public'#10 +
    '    /// <summary>Creates the job.</summary>'#10'    constructor Create;'#10 +
    '    /// <summary>Writes one line with the unit''s state.</summary>'#10 +
    '    /// <param name="pText">The text.</param>'#10'    procedure Hello(const pText: string);'#10 +
    '    /// <summary>Takes the address of FP3AValue.</summary>'#10'    procedure Kick;'#10'  end;'#10#10'///');
  EditText(TPath.Combine(pRoot, 'FP3B.pas'), 'procedure FP3BTick;'#10'begin', 'constructor TFP3Job.Create;'#10'begin'#10 +
    '  inherited Create;'#10'end;'#10#10'procedure TFP3Job.Hello(const pText: string);'#10'begin'#10 +
    '  Writeln(''[b] '', pText, '' name='', GName);'#10'end;'#10#10'procedure TFP3Job.Kick;'#10'begin'#10 +
    '  GValue:= @FP3AValue;'#10'end;'#10#10'procedure FP3BTick;'#10'begin');
end;

/// <summary>Get-Lines: the unit names of every "word Unit" line, in output order.</summary>
function GetLines(const pOut, pWord: string): TArray<string>;
begin
  Result:= [];
  for var M: TMatch in TRegEx.Matches(pOut.Replace(#13#10, #10), '(?m)^' + pWord + ' (\w+)') do
    Result:= Result + [M.Groups[1].Value];
end;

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

function OrderFirst(const pFirst: string): TArray<string>;
begin
  Result:= [pFirst];
  for var U: string in UNITS do
    if U <> pFirst then
      Result:= Result + [U];
end;

function VariantList: TArray<TFP3Variant>;
begin
  SetLength(Result, Length(VARIANT_TAGS));
  for var I: Integer:= 0 to High(VARIANT_TAGS) do
  begin
    Result[I].Tag:= VARIANT_TAGS[I];
    Result[I].Name:= VARIANT_NAMES[I];
  end;
  Result[0].Recipe:= 'metaclass hand-over';
  Result[0].Refused:= '(?m)^- `fp3a -> fp3b`:.*`TFP3Job` \(class\): refused: finalization-order -- (.*)$';
  Result[0].OutRx:= '\[reg\] forget TFP3Job';
  Result[0].Patch:= SetMetaclassVariant;
  Result[1].Recipe:= 'move globals';
  Result[1].Refused:= '(?m)^- `fp3a -> fp3b`:.*refused: ctor-inversion-surface -- `FP3A\.pas:\d+`: `TFP3Job` is constructed ' +
    'here, and the constructor inversion does not cover it: (.*)$';
  Result[1].OutRx:= '\[b\] a stopped name=alive';
  Result[1].Patch:= SetCtorVariant;
end;

{ TFP3Ctx }

constructor TFP3Ctx.Create(pFx: TT4e6Fx);
begin
  inherited Create;
  FFx:= pFx;
  FKeep:= TObjectList<TJSONValue>.Create(True);
end;

destructor TFP3Ctx.Destroy;
begin
  FKeep.Free;
  inherited Destroy;
end;

function TFP3Ctx.NewProj(const pOrder: TArray<string>; const pPatch: TFP3Patch; pNoIndex: Boolean): TFP3Proj;  // dl:ok boolean-flag-parameter@5b3c -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports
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

procedure TFP3Ctx.Index(const pP: TFP3Proj);
begin
  FFx.Run(['index', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
end;

function TFP3Ctx.Build(const pP: TFP3Proj): TFP3Build;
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

function TFP3Ctx.Prog(const pP: TFP3Proj): string;  // dl:ok method-could-be-static@06e4 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var Exe: string:= TPath.Combine(pP.Root, 'Win64\Debug\' + pP.Name + '.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function TFP3Ctx.Plan(const pP: TFP3Proj; pNoProject: Boolean): string;  // dl:ok boolean-flag-parameter@2b17 -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports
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

function TFP3Ctx.Causes(const pP: TFP3Proj): TJSONValue;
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

function TFP3Ctx.RunFix(const pP: TFP3Proj; const pExtra: array of string): TFP3Fix;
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

procedure TDLT4e6CyclefixFinalOrderProofDccTest.SetupFixture;  // dl:ok cyclomatic-complexity@cedc -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6finproof');
  var Ctx: TFP3Ctx:= TFP3Ctx.Create(Fx);
  try
    try
      // M: the order model, compiled and run (six programs)
      for var First: string in UNITS do
      begin
        var Order: TArray<string>:= OrderFirst(First);
        for var Cut: Boolean in CUTS do
        begin
          var LCut: Boolean:= Cut;
          var LOrder: TArray<string>:= Order;
          var PM: TFP3Proj:= Ctx.NewProj(Order,
            procedure(const pRoot: string)
            begin
              if LCut then
              begin
                SetHandCut(pRoot);
                SetDprOrder(pRoot, LOrder + [HOOK]);
              end;
            end, True);
          var B: TFP3Build:= Ctx.Build(PM);
          FRec.Add(MId('build', First, Cut), B.Ok, B.Errors);
          var Out: string:= Ctx.Prog(PM);
          var Init: string:= string.Join(',', GetLines(Out, 'init'));
          var Fin: TArray<string>:= GetLines(Out, 'fin');
          var FinRevL: TArray<string>:= [];
          for var I: Integer:= High(Fin) downto 0 do
            FinRevL:= FinRevL + [Fin[I]];
          var FinRev: string:= string.Join(',', FinRevL);
          var ModelL: TArray<string>:= [];
          for var U: string in ModelOrder(PM.Root) do
            if not SameText(U, HOOK) then
              ModelL:= ModelL + [U];
          var Model: string:= string.Join(',', ModelL);
          var State: string:= (if MatchI(Out, '\[b\] a stopped name=alive') then 'alive'
            else if MatchI(Out, '(?m)\[b\] a stopped name=\r?$') then 'gone' else '?');
          FRec.Add(MId('init', First, Cut), (Init <> '') and SameText(Init, Model), 'run [' + Init + '] model [' + Model + '] ' + Out);
          FRec.Add(MId('fin', First, Cut), SameText(FinRev, Init), 'fin reversed [' + FinRev + '] ' + Out);
          var BBefore: Boolean:= IndexOfExact(ModelL, 'FP3B') < IndexOfExact(ModelL, 'FP3A');
          FRec.Add(MId('state', First, Cut), ((State = 'alive') = BBefore) and (State <> '?'),
            'FP3B ' + State + ' FP3B first=' + BoolText(BBefore) + ' ' + Out);
        end;
      end;

      // A: FP3A first: proved, planned, applied, compiled, same output
      var P: TFP3Proj:= Ctx.NewProj(['FP3A', 'FP3B', 'FP3C'], nil, False);
      var Plan: string:= Ctx.Plan(P);
      var Pa: Integer:= ModelPos(P.Root, 'FP3A');
      var Pb: Integer:= ModelPos(P.Root, 'FP3B');
      FRec.Add(C_A1, MatchI(Plan, CUT_RX), Plan);
      var Want: string:= Format('finalization order: `FP3B` is finalized after `FP3A`: %s, and `FP3B` initializes before `FP3A` ' +
        'in `FinP3.dpr` (position %d before %d; `FP3A` reaches `FP3B` through `FP3C`)', [ORDER3, Pb, Pa]);
      FRec.Add(C_A2, Plan.Contains('- ' + Want), Format('positions %d before %d: ', [Pb, Pa]) + Plan);
      FRec.Add(C_A3, MatchI(Plan, 'Fix it \(mechanical') and not MatchI(Plan, 'refused: finalization-order'), Plan);
      var J: TJSONValue:= Ctx.Causes(P);
      var Edge: TJSONValue:= nil;
      for var Doc: TJSONValue in Items(J) do
        for var Ed: TJSONValue in Items(Member(Member(Doc, 'fix'), 'edges')) do
          if (Edge = nil) and SameText(StrOf(Member(Ed, 'from')), 'fp3a') and SameText(StrOf(Member(Ed, 'to')), 'fp3b') then
            Edge:= Ed;
      FRec.Add(C_A4, (Edge <> nil) and Truthy(Member(Edge, 'chosen')) and StrOf(Member(Edge, 'final_order')).StartsWith(Want) and
        not Truthy(Member(Edge, 'init_order')), (if J = nil then 'null' else J.ToJSON));
      var Base: TFP3Proj:= Ctx.NewProj(['FP3A', 'FP3B', 'FP3C'], nil, True);
      var B0: TFP3Build:= Ctx.Build(Base);
      FRec.Add(C_A5, B0.Ok, B0.Errors);
      var Out0: string:= Ctx.Prog(Base);
      var A: TFP3Fix:= Ctx.RunFix(P, ['--apply']);
      FRec.Add(C_A6, (A.ExitCode = 0) and (A.KindCount = 0), 'exit=' + A.ExitCode.ToString + ' kinds=' + A.Kinds + ' ' + A.Reasons);
      var B1: TFP3Build:= Ctx.Build(P);
      FRec.Add(C_A7, B1.Ok, B1.Errors);
      var Out1: string:= Ctx.Prog(P);
      FRec.Add(C_A8, (Out0 <> NO_EXE) and (Out1 = Out0) and MatchI(Out0, '\[b\] a stopped name=alive'),
        'before=[' + Out0 + '] after=[' + Out1 + ']');

      // G: the applied program with the .dpr order reversed: the hazard is real
      var DprPath: string:= TPath.Combine(P.Root, DPR + '.dpr');
      var Dt: string:= TFile.ReadAllText(DprPath, TEncoding.ASCII);
      var Leaves: TArray<string>:= TDirectory.GetFiles(P.Root, 'FP3B.*.pas');
      TArray.Sort<string>(Leaves);
      var Leaf: string:= (if Length(Leaves) > 0 then TPath.GetFileNameWithoutExtension(Leaves[0]) else '');
      TFile.WriteAllText(DprPath, TRegEx.Replace(Dt, '(?s)uses\r\n.*?;\r\n', 'uses'#13#10'  FP3B in ''FP3B.pas'','#13#10 +
        '  FP3A in ''FP3A.pas'','#13#10'  FP3C in ''FP3C.pas'','#13#10'  ' + Leaf + ' in ''' + Leaf + '.pas'';'#13#10),
        TEncoding.ASCII);
      Ctx.Build(P);
      var Out2: string:= Ctx.Prog(P);
      FRec.Add(C_G1, (Out2 <> Out0) and MatchI(Out2, '(?m)\[b\] a stopped name=\r?$'), 'leaf=' + Leaf + ' out=[' + Out2 + ']');

      // B: the other two orders: FP3A already initializes first, the cut leaves the order unchanged
      for var First: string in B_FIRSTS do
      begin
        P:= Ctx.NewProj(OrderFirst(First), nil, False);
        Plan:= Ctx.Plan(P);
        Pa:= ModelPos(P.Root, 'FP3A');
        Pb:= ModelPos(P.Root, 'FP3B');
        Want:= Format('finalization order: unchanged by the cut: `FP3B` is finalized before `FP3A` with the cycle as written and ' +
          'after the cut: %s, and in `FinP3.dpr` `FP3A` (position %d) initializes before `FP3B` (position %d)', [ORDER3, Pa, Pb]);
        FRec.Add(IdB(First), MatchI(Plan, CUT_RX) and Plan.Contains(Want) and not RxMatch(Plan, REFUSED_RX).Success,
          Want + ' :: ' + Plan);
      end;

      // C: a two-unit cycle, never provable, the old certain wording
      P:= Ctx.NewProj(['FP3A', 'FP3B', 'FP3C'],
        procedure(const pRoot: string)
        begin
          EditText(TPath.Combine(pRoot, 'FP3A.pas'), 'uses'#10'  FP3C, FP3B;', 'uses'#10'  FP3B;');
          EditText(TPath.Combine(pRoot, 'FP3A.pas'), '  GPing:= @FP3CPing;'#10, '');
          EditText(TPath.Combine(pRoot, 'FP3A.pas'), 'var'#10'  GPing: procedure;'#10#10, '');
        end, False);
      Plan:= Ctx.Plan(P);
      var MC: TMatch:= RxMatch(Plan, REFUSED_RX);
      FRec.Add(C_C1, MC.Success and MC.Groups[1].Value.Contains('and after the cut `FP3B` is finalized first: its finalization ' +
        'section (line'), Plan);

      // D: a conditional path entry; no program
      P:= Ctx.NewProj(['FP3A', 'FP3B', 'FP3C'],
        procedure(const pRoot: string)
        begin
          EditText(TPath.Combine(pRoot, 'FP3C.pas'), 'uses'#10'  FP3B;', 'uses'#10'  {$IFDEF MSWINDOWS}'#10'  FP3B'#10'  {$ENDIF}'#10'  ;');
        end, False);
      var IfLine: Integer:= IndexOfExact(TFile.ReadAllLines(TPath.Combine(P.Root, 'FP3C.pas')), '  {$IFDEF MSWINDOWS}') + 1;
      Plan:= Ctx.Plan(P);
      var MD: TMatch:= RxMatch(Plan, REFUSED_RX);
      FRec.Add(C_D1, MD.Success and MD.Groups[1].Value.Contains('conditional uses entry (`FP3C.pas:' + IfLine.ToString + '`)'),
        'FP3C.pas:' + IfLine.ToString + ' :: ' + Plan);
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

      // E: Part B predicted after Part A: re-checked
      P:= Ctx.NewProj(['FP3A', 'FP3B', 'FP3C'],
        procedure(const pRoot: string)
        begin
          EditText(TPath.Combine(pRoot, 'FP3A.pas'), 'interface'#10, 'interface'#10#10'uses'#10'  FP3C, FP3B;'#10);
          EditText(TPath.Combine(pRoot, 'FP3A.pas'), 'implementation'#10#10'uses'#10'  FP3C, FP3B;'#10, 'implementation'#10);
          EditText(TPath.Combine(pRoot, 'FP3B.pas'), 'interface'#10, 'interface'#10#10'uses'#10'  FP3A;'#10);
          EditText(TPath.Combine(pRoot, 'FP3B.pas'), 'implementation'#10#10'uses'#10'  FP3A;'#10, 'implementation'#10);
        end, False);
      Plan:= Ctx.Plan(P);
      var ME: TMatch:= RxMatch(Plan, REFUSED_RX);
      FRec.Add(C_E1, ME.Success and ME.Groups[1].Value.TrimRight.EndsWith('; re-checked against the program order once Part A is applied'), Plan);

      // F / H: the metaclass hand-over and the constructor inversion
      for var V: TFP3Variant in VariantList do
      begin
        var VId: TArray<string>:= VarIds(V.Tag, V.Name);
        var RecipeRx: string:= '(?m)^- `fp3a -> fp3b`: recipe: ' + V.Recipe + ' -- \*\*cut by this plan\*\*';
        P:= Ctx.NewProj(['FP3A', 'FP3B', 'FP3C'], V.Patch, False);
        Plan:= Ctx.Plan(P);
        Pa:= ModelPos(P.Root, 'FP3A');
        Pb:= ModelPos(P.Root, 'FP3B');
        Want:= Format('finalization order: `FP3B` is finalized after `FP3A`: %s, and `FP3B` initializes before `FP3A` in ' +
          '`FinP3.dpr` (position %d before %d;', [ORDER3, Pb, Pa]);
        FRec.Add(VId[0], MatchI(Plan, RecipeRx) and Plan.Contains(Want), Want + ' :: ' + Plan);
        var VBase: TFP3Proj:= Ctx.NewProj(['FP3A', 'FP3B', 'FP3C'], V.Patch, True);
        var VB0: TFP3Build:= Ctx.Build(VBase);
        var VOut0: string:= Ctx.Prog(VBase);
        var VA: TFP3Fix:= Ctx.RunFix(P, ['--apply']);
        var VB1: TFP3Build:= Ctx.Build(P);
        var VOut1: string:= Ctx.Prog(P);
        FRec.Add(VId[1], VB0.Ok and (VA.ExitCode = 0) and (VA.KindCount = 0) and VB1.Ok and (VOut1 = VOut0) and  // dl:ok boolean-expression-complexity@09ca -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
          MatchI(VOut0, V.OutRx), 'exit=' + VA.ExitCode.ToString + ' ' + VA.Reasons + ' b0=' + VB0.Errors + ' b1=' + VB1.Errors +
          ' before=[' + VOut0 + '] after=[' + VOut1 + ']');
        P:= Ctx.NewProj(['FP3B', 'FP3A', 'FP3C'], V.Patch, False);
        Plan:= Ctx.Plan(P);
        FRec.Add(VId[2], not RxMatch(Plan, V.Refused).Success and MatchI(Plan, RecipeRx) and
          Plan.Contains('finalization order: unchanged by the cut: `FP3B` is finalized before `FP3A`'), Plan);
      end;
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Ctx.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixFinalOrderProofDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixFinalOrderProofDccTest.TT4e6CyclefixFinalOrderProofDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixFinalOrderProofDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixFinalOrderProofDccTest);

end.
