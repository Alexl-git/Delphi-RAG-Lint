unit DLT.T4e8.RefactExtractInterface;

/// <summary>Twin of run_refact_extract_interface.ps1 (lane 146 g3, E-REFACTOR-5): `extract-interface` declares an interface
/// from the members the project uses, adds it to the class, and writes only after a build on a scratch mirror AND the compile
/// gate. The fixture tests\fixtures\refactor\extractiface\EiWidget.pas marks each member IN / LEFT kind / OUT and each refused
/// class; plan half, exit-2 surface, real bytes of an apply (a NEW program calls through the interface), reparent, the scratch
/// gate (compile error, unusable project, absolute output folder) and the rollback via DRAGLINT_GATE_TEST_BREAK=1.</summary>
/// <remarks>Plan and surface halves are compile-free; the apply halves build with msbuild / dcc64 and run the engine's compile
/// gate under one TT4eDcc slot in the scratch folder and are skipped with a SKIP text without rsvars.bat, like the runner. The
/// engine keeps its gate scratch (C:\TEMP\draglint_cyclefix_*) on a refusal; this twin removes the ones it caused. The runner's
/// 55 checks -> 55 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_refact_extract_interface.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8RefactExtractInterfaceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8RefactExtractInterfaceCheck(const pId: string);
  end;

implementation

uses
  DLT.Paths,
  DLT.Temp,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e8.Common,
  DLT.T4e8.RefactLab;

const
  FIXTURE = 'tests\fixtures\refactor\extractiface';
  EXIT_USAGE = 2;
  EXIT_REFUSED = 1;
  GATE_ENV = 'DRAGLINT_GATE_TEST_BREAK';
  SKIP_TEXT = 'SKIP the apply half: no rsvars.bat';
  FIRST_APPLY_ID = 30;
  MIN_IN = 6;
  MIN_OUT = 3;
  MIN_LEFT_KINDS = 5;
  OVERLOADS = 2;
  GUID_LEN = 36;
  D11_CLASSES: array[0..4] of string = ('TEiGeneric', 'TInner', 'TEiIfdef', 'TEiTaken', 'TEiNothing');
  D11_KINDS: array[0..4] of string = ('generic-class', 'nested-class', 'ifdef-in-class', 'name-taken', 'no-used-members');
  IDS_ALL: array[0..54] of string = ('D1 the plan exits 0', 'D2 the document is extract-interface/1',
    'C1 control: the markers hold every outcome', 'D3 every member gets its marked outcome',
    'P1 control: the comparer sees a wrong outcome', 'D4 a directive the interface cannot hold is gone, overload stays',
    'D5 the accessors of a used property join it, private as they are', 'D6 the own class in a signature gets a forward',
    'D7 the heritage entry is planned', 'D8 the GUID is the same on a second plan',
    'D9 --members replaces the set, --name names it, an unknown member is named', 'D10 --members cannot widen visibility',
    'D11 TEiGeneric refuses generic-class', 'D11 TInner refuses nested-class', 'D11 TEiIfdef refuses ifdef-in-class',
    'D11 TEiTaken refuses name-taken', 'D11 TEiNothing refuses no-used-members', 'D12 no IInterface: refused, the flag named',
    'D13 --reparent-interfaced stops at a direct TObject parent',
    'D15 norefcount without System.Generics.Defaults in the unit: refused base-unit-missing',
    'D16 norefcount keeps the TObject-parent-only rule (control)', 'D17 norefcount: the parent is TSingletonImplementation',
    'D18 the bare flag still writes TInterfacedObject (control)', 'D14 the plans wrote nothing', 'S1 no --class exits 2',
    'S2 --apply without --project exits 2', 'S3 --apply --no-compile exits 2', 'S4 an unknown class exits 2',
    'S5 --apply on a refusal exits 1', 'S6 none of them wrote anything', 'A0 the untouched program builds',
    'A1 --apply exits 0, applied', 'A2 the file holds the planned text, byte for byte',
    'A3 the plan text and the heritage entry are the ONLY change',
    'A4 the interface stands before the class and its doc comment', 'A5 a backup and recovery.txt', 'A6 CRLF kept',
    'A7 the program prints what it printed', 'P2 control: the comparison sees a changed output',
    'A8 a NEW program compiles against the interface', 'A9 a call through the interface reaches the override and the class',
    'A10 fixed point: a second run after a re-index is name-taken', 'A11 --reparent-interfaced applies',
    'A12 the parent is written', 'A13 the program still prints what it printed',
    'G1 a rewrite only a build rejects: exit 1, scratch-compile-error', 'G2 the first dcc line is named',
    'G3 the tree is byte- and time-identical, no backup', 'G4 the real tree was never built',
    'G5 a project the mirror cannot build: exit 1, scratch-unusable', 'G6 the tree is identical',
    'G7 the scratch build passed, the real baseline failed by construction',
    'G8 the scratch build linked nothing into an absolute output folder', 'R1 past the scratch, a failed after build rolls back',
    'R2 the tree is byte- and time-identical');

type
  TMap = TDictionary<string, string>;

function Ids: TArray<string>;
begin
  SetLength(Result, Length(IDS_ALL));
  for var I: Integer:= 0 to High(IDS_ALL) do
    Result[I]:= IDS_ALL[I];
end;

/// <summary>Records the next check of the runner's fixed order.</summary>
procedure Chk(pRec: TC4Rec; pOk: Boolean; const pDetail: string);
begin
  pRec.Add(IDS_ALL[pRec.Count], pOk, pDetail);
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function NewMap: TMap;
begin
  Result:= TMap.Create(TIStringComparer.Ordinal);
end;

function ReadMarkers(const pPath: string): TMap;
begin
  Result:= NewMap;
  var InClass: Boolean:= False;
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    if Rx(L, '//\s*EXTRACT\s*$') then
    begin
      InClass:= True;
      Continue;
    end;
    if InClass and Rx(L, '^\s*end;') then
      Break;
    if InClass then
    begin
      var M: TMatch:= TRegEx.Match(L, '^\s*(?:(?:class\s+)?(?:function|procedure|constructor|property)\s+)?(\w+).*//\s*(IN|OUT|LEFT [a-z-]+)\s*$',
        [roIgnoreCase]);
      if M.Success then
        Result.AddOrSetValue(M.Groups[1].Value, M.Groups[2].Value);
    end;
  end;
end;

function Outcomes(pPlan: TJSONValue): TMap;
begin
  Result:= NewMap;
  var A: TJSONArray:= TT4e8Refact.Arr(pPlan, 'members');
  if A <> nil then
    for var E: TJSONValue in A do
      Result.AddOrSetValue(E.GetValue<string>('name', ''), 'IN');
  A:= TT4e8Refact.Arr(pPlan, 'left_out');
  if A <> nil then
    for var E: TJSONValue in A do
      Result.AddOrSetValue(E.GetValue<string>('name', ''), 'LEFT ' + E.GetValue<string>('left_kind', ''));
end;

function CompareMap(pWant, pGot: TMap): TArray<string>;
begin
  Result:= [];
  for var K: string in pWant.Keys do
  begin
    var W: string:= (if pWant[K] = 'OUT' then '' else pWant[K]);
    var G: string;
    if not pGot.TryGetValue(K, G) then
      G:= '';
    if not (W = G) then  // dl:ok nonminimal-bool@e9af -- REVIEWED 2026-12-08 DTEST4E-LINT: test condition mirrors the runner expression one-to-one
      Result:= Result + [K + ': want [' + W + '] got [' + G + ']'];
  end;
end;

function LeftOutKinds(pJ: TJSONValue; const pKind: string): Integer;
begin
  Result:= 0;
  var A: TJSONArray:= TT4e8Refact.Arr(pJ, 'left_out');
  if A <> nil then
    for var E: TJSONValue in A do
      if SameText(E.GetValue<string>('left_kind', ''), pKind) then
        Inc(Result);
end;

function ProgText(const pExe: string; const pSep: string): string;
begin
  Result:= '';
  if TFile.Exists(pExe) then
    Result:= string.Join(pSep, TT4e8.Lines(TDLProcess.Run(pExe, [], TPath.GetDirectoryName(pExe)).StdOut));
end;

procedure PlanHalf(pRec: TC4Rec; R: TT4e8Refact; Fx: TT4e8Fx);  // dl:ok param-name-prefix@b094 -- REVIEWED 2026-12-08 DTEST4E-LINT: test callback signature fixed by the DUnitX / RTL declaration
begin
  var A: TT4e8Proj:= R.NewProject('plan');
  var UnitPath: string:= TPath.Combine(A.Dir, 'EiWidget.pas');
  var Base: TArray<string>:= ['extract-interface', '--db', A.Db, '--project', A.Proj, '--library-db', 'none', '--format', 'json'];
  var Before: string:= TT4e8Refact.TreeHash(A.Dir);
  var Plan: TC4Res:= R.RunJson(Base + ['--class', 'TEiWidget', '--plan']);
  Chk(pRec, Plan.Code = 0, 'exit ' + Plan.Code.ToString);
  Chk(pRec, SameText(TT4e8Refact.Str(Plan.J, 'schema'), 'extract-interface/1'), TT4e8Refact.Str(Plan.J, 'schema'));
  var Want: TMap:= ReadMarkers(UnitPath);
  var Got: TMap:= Outcomes(Plan.J);
  try
    var InN, OutN: Integer;
    InN:= 0;
    OutN:= 0;
    var Kinds: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var V: string in Want.Values do
      begin
        if V = 'IN' then
          Inc(InN);
        if V = 'OUT' then
          Inc(OutN);
        if V.StartsWith('LEFT') then
          Kinds.AddOrSetValue(V, True);
      end;
      Chk(pRec, (InN >= MIN_IN) and (OutN >= MIN_OUT) and (Kinds.Count >= MIN_LEFT_KINDS), 'in=' + InN.ToString + ' out=' + OutN.ToString +
        ' leftKinds=' + Kinds.Count.ToString);
    finally
      Kinds.Free;
    end;
    var Bad: TArray<string>:= CompareMap(Want, Got);
    Chk(pRec, Length(Bad) = 0, #10'    ' + string.Join(#10'    ', Bad));
    var Wrong: TMap:= NewMap;
    try
      for var P: TPair<string, string> in Got do
        Wrong.Add(P.Key, P.Value);
      Wrong.AddOrSetValue('Hidden', 'IN');
      Chk(pRec, Length(CompareMap(Want, Wrong)) > 0, 'a wrong outcome went unnoticed');
    finally
      Wrong.Free;
    end;
  finally
    Got.Free;
    Want.Free;
  end;
  var Text: string:= TT4e8Refact.Str(Plan.J, 'text');
  Chk(pRec, Rx(Text, 'function Virt: string;') and not Rx(Text, 'virtual') and (TRegEx.Matches(Text, 'overload;', [roIgnoreCase]).Count = OVERLOADS),
    'plan text');
  Chk(pRec, Rx(Text, 'function GetCount') and Rx(Text, 'procedure SetCount') and
    Rx(Text, 'property Count: Integer read GetCount write SetCount;'), 'plan text');
  Chk(pRec, TT4e8Refact.IsTrue(Plan.J, 'adds_forward') and Rx(Text, '(?m)^\s*TEiWidget = class;'), 'forward');
  Chk(pRec, SameText(TT4e8Refact.Str(Plan.J, 'heritage_after'), 'TEiWidget = class(TInterfacedObject, IEiWidget)'),
    TT4e8Refact.Str(Plan.J, 'heritage_after'));
  var Again: TC4Res:= R.RunJson(Base + ['--class', 'TEiWidget', '--plan']);
  Chk(pRec, SameText(TT4e8Refact.Str(Plan.J, 'guid'), TT4e8Refact.Str(Again.J, 'guid')) and
    (Length(TT4e8Refact.Str(Plan.J, 'guid')) = GUID_LEN + 2) and TRegEx.IsMatch(TT4e8Refact.Str(Plan.J, 'guid'), '^\{[0-9A-F-]{36}\}$', [roIgnoreCase]),
    TT4e8Refact.Str(Plan.J, 'guid'));
  var Mine: TC4Res:= R.RunJson(Base + ['--class', 'TEiWidget', '--plan', '--members', 'Value,Nope', '--name', 'IMine']);
  var MemA: TJSONArray:= TT4e8Refact.Arr(Mine.J, 'members');
  Chk(pRec, (MemA <> nil) and (MemA.Count = 1) and SameText(MemA.Items[0].GetValue<string>('name', ''), 'Value') and
    SameText(TT4e8Refact.Str(Mine.J, 'interface'), 'IMine') and (LeftOutKinds(Mine.J, 'no-such-member') = 1), 'members/name');
  var Hid: TC4Res:= R.RunJson(Base + ['--class', 'TEiWidget', '--plan', '--members', 'Hidden']);
  Chk(pRec, (TT4e8Refact.Str(Hid.J, 'refusal.kind') = 'no-used-members') and (LeftOutKinds(Hid.J, 'not-public') = 1),
    TT4e8Refact.Str(Hid.J, 'refusal.kind'));
  for var I: Integer:= 0 to High(D11_CLASSES) do
  begin
    var Rf: TC4Res:= R.RunJson(Base + ['--class', D11_CLASSES[I], '--plan']);
    Chk(pRec, (TT4e8Refact.Str(Rf.J, 'refusal.kind') = D11_KINDS[I]) and (TT4e8Refact.Str(Rf.J, 'refusal.reason') <> '') and (Rf.Code = 0),
      TT4e8Refact.Str(Rf.J, 'refusal.kind') + '; exit ' + Rf.Code.ToString);
  end;
  var D12: TC4Res:= R.RunJson(Base + ['--class', 'TEiPlain', '--plan']);
  Chk(pRec, (TT4e8Refact.Str(D12.J, 'refusal.kind') = 'no-iinterface') and Rx(TT4e8Refact.Str(D12.J, 'refusal.reason'), 'reparent-interfaced'),
    TT4e8Refact.Str(D12.J, 'refusal.kind'));
  var D13: TC4Res:= R.RunJson(Base + ['--class', 'TEiDeep', '--plan', '--reparent-interfaced']);
  Chk(pRec, TT4e8Refact.Str(D13.J, 'refusal.kind') = 'no-iinterface', TT4e8Refact.Str(D13.J, 'refusal.kind'));
  var D15: TC4Res:= R.RunJson(Base + ['--class', 'TEiPlain', '--plan', '--reparent-interfaced=norefcount']);
  Chk(pRec, (TT4e8Refact.Str(D15.J, 'refusal.kind') = 'base-unit-missing') and Rx(TT4e8Refact.Str(D15.J, 'refusal.reason'), 'Generics.Defaults'),
    TT4e8Refact.Str(D15.J, 'refusal.kind'));
  var D16: TC4Res:= R.RunJson(Base + ['--class', 'TEiDeep', '--plan', '--reparent-interfaced=norefcount']);
  Chk(pRec, TT4e8Refact.Str(D16.J, 'refusal.kind') = 'no-iinterface', TT4e8Refact.Str(D16.J, 'refusal.kind'));
  var N: TT4e8Proj:= R.NewProject('norefcount');
  var NUnit: string:= TPath.Combine(N.Dir, 'EiWidget.pas');
  TFile.WriteAllText(NUnit, TRegEx.Replace(TFile.ReadAllText(NUnit, TEncoding.ASCII), '^implementation\s*$',
    'implementation'#13#10#13#10'uses System.Generics.Defaults;', [roMultiLine, roIgnoreCase]), TEncoding.ASCII);
  R.Reindex(N);
  var NBase: TArray<string>:= ['extract-interface', '--db', N.Db, '--project', N.Proj, '--library-db', 'none', '--format', 'json'];
  var D17: TC4Res:= R.RunJson(NBase + ['--class', 'TEiPlain', '--plan', '--reparent-interfaced=norefcount']);
  Chk(pRec, SameText(TT4e8Refact.Str(D17.J, 'heritage_after'), 'TEiPlain = class(TSingletonImplementation, IEiPlain)'),
    TT4e8Refact.Str(D17.J, 'heritage_after') + ' ' + TT4e8Refact.Str(D17.J, 'refusal.kind'));
  var D18: TC4Res:= R.RunJson(NBase + ['--class', 'TEiPlain', '--plan', '--reparent-interfaced']);
  Chk(pRec, SameText(TT4e8Refact.Str(D18.J, 'heritage_after'), 'TEiPlain = class(TInterfacedObject, IEiPlain)'),
    TT4e8Refact.Str(D18.J, 'heritage_after'));
  Chk(pRec, TT4e8Refact.TreeHash(A.Dir) = Before, 'the plans changed the tree');
  // ---- surface
  var S1: TC4Res:= Fx.Run(['extract-interface', '--db', A.Db, '--library-db', 'none']);
  Chk(pRec, S1.Code = EXIT_USAGE, 'exit ' + S1.Code.ToString);
  var S2: TC4Res:= Fx.Run(['extract-interface', '--db', A.Db, '--library-db', 'none', '--class', 'TEiWidget', '--apply']);
  Chk(pRec, S2.Code = EXIT_USAGE, 'exit ' + S2.Code.ToString);
  var S3: TC4Res:= R.RunJson(Base + ['--class', 'TEiWidget', '--apply', '--no-compile']);
  Chk(pRec, S3.Code = EXIT_USAGE, 'exit ' + S3.Code.ToString);
  var S4: TC4Res:= R.RunJson(Base + ['--class', 'TNoSuchClass', '--plan']);
  Chk(pRec, S4.Code = EXIT_USAGE, 'exit ' + S4.Code.ToString);
  var S5: TC4Res:= R.RunJson(Base + ['--class', 'TEiGeneric', '--apply']);
  Chk(pRec, S5.Code = EXIT_REFUSED, 'exit ' + S5.Code.ToString);
  Chk(pRec, TT4e8Refact.TreeHash(A.Dir) = Before, 'a refused command changed the tree');
end;

procedure ApplyHalf(pRec: TC4Rec; R: TT4e8Refact; Fx: TT4e8Fx);  // dl:ok param-name-prefix@78f2, parameter-type-too-wide@78f2, data-clump@78f2 -- REVIEWED 2026-12-08 DTEST4E-LINT: test callback signature fixed by the DUnitX / RTL declaration; REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario
begin
  var B: TT4e8Proj:= R.NewProject('apply');
  var BUnit: string:= TPath.Combine(B.Dir, 'EiWidget.pas');
  var Prog: string:= TPath.Combine(B.Dir, 'Win64\Debug\EiProj.exe');
  var BBase: TArray<string>:= ['extract-interface', '--db', B.Db, '--project', B.Proj, '--library-db', 'none', '--format', 'json'];
  var Orig: string:= TFile.ReadAllText(BUnit, TEncoding.ASCII);
  var Built: Boolean:= R.Build(B.Proj, 'apply');
  Chk(pRec, Built, 'msbuild of the untouched program');
  var Out1: string:= ProgText(Prog, #10);
  var Planned: TC4Res:= R.RunJson(BBase + ['--class', 'TEiWidget', '--plan']);
  var PText: string:= TT4e8Refact.Str(Planned.J, 'text');
  var Ap: TC4Res:= R.RunJson(BBase + ['--class', 'TEiWidget', '--build-in-project', '--apply'], True);
  Chk(pRec, (Ap.Code = 0) and TT4e8Refact.IsTrue(Ap.J, 'applied'), 'exit ' + Ap.Code.ToString + '; ' + TT4e8Refact.Str(Ap.J, 'gate.refusal') + ' ' +
    TT4e8Refact.Str(Ap.J, 'gate.detail'));
  var T: string:= TFile.ReadAllText(BUnit, TEncoding.ASCII);
  Chk(pRec, (PText <> '') and T.Contains(PText), 'planned text in the unit');
  var Restored: string:= T.Replace(PText, '').Replace('class(TInterfacedObject, IEiWidget)', 'class(TInterfacedObject)');
  Chk(pRec, Restored = Orig, 'the diff is more than the plan text and heritage');
  Chk(pRec, T.IndexOf('IEiWidget = interface') < T.IndexOf('/// <summary>The main case.'), 'interface position');
  Chk(pRec, TFile.Exists(BUnit + '.BCK1') and TFile.Exists(TPath.Combine(B.Dir, 'recovery.txt')), 'backup / recovery.txt');
  Chk(pRec, TT4e8Refact.BareLf(BUnit) = 0, TT4e8Refact.BareLf(BUnit).ToString + ' bare LF');
  var Out2: string:= ProgText(Prog, #10);
  Chk(pRec, (Out1 <> '') and (Out1 = Out2), '[' + Out1 + '] vs [' + Out2 + ']');
  Chk(pRec, Out1 <> Out2 + 'x', 'a changed output went unnoticed');
  TFile.WriteAllText(TPath.Combine(B.Dir, 'EiProof.dpr'), 'program EiProof;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses EiWidget;'#13#10 +
    'var I: IEiWidget;'#13#10'begin'#13#10'  I:= TEiDesc.Create;'#13#10'  I.Count:= 11;'#13#10'  I.Over(''abc'');'#13#10 +
    '  Writeln(I.Virt, '' '', I.Count, '' '', I.Sum(1, 2), '' '', I.Value);'#13#10'end.'#13#10, TEncoding.ASCII);
  var Pr: TDLProcResult:= TT4e8.GatedBat(Fx.Work, 'proof.bat', ['cd /d "' + B.Dir + '"', 'dcc64 -B -Q EiProof.dpr']);
  Chk(pRec, Pr.StdOut.Contains('BUILD_EXITCODE=0'), TT4e8.Tail(Pr.StdOut, 4));  // dl:ok magic-literal@0a79 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Po: string:= ProgText(TPath.Combine(B.Dir, 'EiProof.exe'), '');
  Chk(pRec, Po = 'desc 3 3 42', '[' + Po + ']');
  R.Reindex(B);
  var Fp: TC4Res:= R.RunJson(BBase + ['--class', 'TEiWidget', '--plan']);
  Chk(pRec, TT4e8Refact.Str(Fp.J, 'refusal.kind') = 'name-taken', TT4e8Refact.Str(Fp.J, 'refusal.kind'));
  // ---- reparent
  var C: TT4e8Proj:= R.NewProject('reparent');
  var Rp: TC4Res:= R.RunJson(['extract-interface', '--db', C.Db, '--project', C.Proj, '--library-db', 'none', '--format', 'json', '--class', 'TEiPlain',
    '--reparent-interfaced', '--build-in-project', '--apply'], True);
  Chk(pRec, (Rp.Code = 0) and TT4e8Refact.IsTrue(Rp.J, 'applied'), 'exit ' + Rp.Code.ToString + '; ' + TT4e8Refact.Str(Rp.J, 'gate.refusal') + ' ' +
    TT4e8Refact.Str(Rp.J, 'gate.detail'));
  Chk(pRec, Rx(TFile.ReadAllText(TPath.Combine(C.Dir, 'EiWidget.pas'), TEncoding.ASCII), 'TEiPlain = class\(TInterfacedObject, IEiPlain\)'), 'parent');
  Chk(pRec, ProgText(TPath.Combine(C.Dir, 'Win64\Debug\EiProj.exe'), #10) = Out1, 'program output after the reparent');
  // ---- the scratch gate
  var D: TT4e8Proj:= R.NewProject('broken');
  var DBefore: string:= TT4e8Refact.TreeHash(D.Dir);
  var G1: TC4Res:= R.RunJson(['extract-interface', '--db', D.Db, '--project', D.Proj, '--library-db', 'none', '--format', 'json', '--class', 'TEiBroken',
    '--apply'], True);
  Chk(pRec, (G1.Code = EXIT_REFUSED) and (TT4e8Refact.Str(G1.J, 'gate.refusal') = 'scratch-compile-error'),
    'exit ' + G1.Code.ToString + '; ' + TT4e8Refact.Str(G1.J, 'gate.refusal') + ' ' + TT4e8Refact.Str(G1.J, 'gate.detail'));
  Chk(pRec, Rx(TT4e8Refact.Str(G1.J, 'gate.detail'), 'E\d{4}'), TT4e8Refact.Str(G1.J, 'gate.detail'));
  Chk(pRec, TT4e8Refact.TreeHash(D.Dir) = DBefore, 'the refusal left a change');
  Chk(pRec, not TDirectory.Exists(TPath.Combine(D.Dir, 'Win64')), 'the real tree was built');
  var E: TT4e8Proj:= R.NewProject('unusable');
  var Use: string:= TPath.Combine(E.Dir, 'EiUse.pas');
  TFile.AppendAllText(Use, 'this does not compile', TEncoding.ASCII);
  TFile.WriteAllText(Use, TFile.ReadAllText(Use, TEncoding.ASCII).Replace('procedure RunAll;'#13#10#13#10'implementation',
    'procedure RunAll;'#13#10'nonsense here;'#13#10#13#10'implementation'), TEncoding.ASCII);  // dl:ok duplicate-code@9eb2 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var EBefore: string:= TT4e8Refact.TreeHash(E.Dir);
  var G5: TC4Res:= R.RunJson(['extract-interface', '--db', E.Db, '--project', E.Proj, '--library-db', 'none', '--format', 'json', '--class', 'TEiWidget',
    '--apply'], True);
  Chk(pRec, (G5.Code = EXIT_REFUSED) and (TT4e8Refact.Str(G5.J, 'gate.refusal') = 'scratch-unusable'),
    'exit ' + G5.Code.ToString + '; ' + TT4e8Refact.Str(G5.J, 'gate.refusal'));
  Chk(pRec, TT4e8Refact.TreeHash(E.Dir) = EBefore, 'the refusal left a change');
  var F: TT4e8Proj:= R.NewProject('outputs');
  var Abs: string:= Fx.P('absolute_output');
  TDirectory.CreateDirectory(Abs);
  TFile.WriteAllText(F.Proj, TFile.ReadAllText(F.Proj, TEncoding.ASCII).Replace('<DCC_ExeOutput>.\$(Platform)\$(Config)</DCC_ExeOutput>',
    '<DCC_ExeOutput>' + Abs + '</DCC_ExeOutput>'), TEncoding.ASCII);
  var Wrap: string:= TPath.Combine(Fx.P('rs'), 'rsvars.bat');
  TDirectory.CreateDirectory(Fx.P('rs'));
  { 2.12: the first call reads the output folders, the second is the scratch build; every later one finds no compiler }
  TFile.WriteAllText(Wrap, '@echo off'#13#10'if exist "%~dp0twice" goto broken'#13#10'if exist "%~dp0once" (echo x> "%~dp0twice") else (echo x> "%~dp0once")'#13#10 +
    'call "' + TDLPaths.Repo('build\rsvars64.bat') + '"'#13#10'exit /b 0'#13#10':broken'#13#10'set PATH='#13#10, TEncoding.ASCII);
  var G7: TC4Res:= R.RunJson(['extract-interface', '--db', F.Db, '--project', F.Proj, '--library-db', 'none', '--format', 'json', '--class', 'TEiWidget',
    '--apply', '--rsvars', Wrap], True);
  Chk(pRec, TT4e8Refact.Str(G7.J, 'gate.refusal') = 'dirty-baseline', TT4e8Refact.Str(G7.J, 'gate.refusal') + ' ' + TT4e8Refact.Str(G7.J, 'gate.detail'));
  Chk(pRec, Length(TDirectory.GetFiles(Abs)) = 0, Length(TDirectory.GetFiles(Abs)).ToString + ' files');
  // ---- the second gate
  var G: TT4e8Proj:= R.NewProject('rollback');
  var GBefore: string:= TT4e8Refact.TreeHash(G.Dir);
  SetEnvironmentVariable(GATE_ENV, '1');
  var Rb: TC4Res;
  try
    Rb:= R.RunJson(['extract-interface', '--db', G.Db, '--project', G.Proj, '--library-db', 'none', '--format', 'json', '--class', 'TEiWidget', '--apply'],
      True);
  finally
    SetEnvironmentVariable(GATE_ENV, nil);
  end;
  Chk(pRec, (Rb.Code = EXIT_REFUSED) and (TT4e8Refact.Str(Rb.J, 'gate.refusal') = 'compile-error') and TT4e8Refact.IsTrue(Rb.J, 'gate.rolled_back'),
    'exit ' + Rb.Code.ToString + '; ' + TT4e8Refact.Str(Rb.J, 'gate.refusal'));
  Chk(pRec, TT4e8Refact.TreeHash(G.Dir) = GBefore, 'the rollback left a change');
end;

/// <summary>Removes the engine's kept gate scratch (v152 DDFIX5) that this run caused.</summary>
procedure CleanGateScratch(pStart: TDateTime);
begin
  for var D: string in TDirectory.GetDirectories(TPath.Combine(TDLTemp.Run.Root, 'tmp'), 'draglint_cyclefix_*') do
    if (TDirectory.GetCreationTime(D) >= pStart) and TFile.Exists(TPath.Combine(D, 'mirror\EiProj.dproj')) then
      try
        TDirectory.Delete(D, True);
      except  // dl:ok try-except-swallowed@7f76 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
        on EInOutError do
          Continue;
      end;
end;

procedure RunAll(pRec: TC4Rec);
begin
  var Start: TDateTime:= IncSecond(Now, -2);  // dl:ok magic-literal@03ca -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Fx: TT4e8Fx:= TT4e8Fx.Create('t4e8extif');
  try
    var R: TT4e8Refact:= TT4e8Refact.Create(Fx, FIXTURE, 'EiProj.dproj');
    try
      try
        PlanHalf(pRec, R, Fx);
        if not TT4eDcc.Available then
        begin
          for var I: Integer:= FIRST_APPLY_ID to High(IDS_ALL) do
            pRec.Add(IDS_ALL[I], True, SKIP_TEXT);
          Exit;
        end;
        ApplyHalf(pRec, R, Fx);
      finally
        CleanGateScratch(Start);
      end;
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8RefactExtractInterfaceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  try
    RunAll(FRec);
  except
    on E: Exception do
      TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
  end;
end;

procedure TDLT4e8RefactExtractInterfaceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8RefactExtractInterfaceTest.TT4e8RefactExtractInterfaceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8RefactExtractInterfaceCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8RefactExtractInterfaceTest);

end.
