unit DLT.T5cs2.EnumHelperCli;

/// <summary>PARTIAL twin of the CLI half of tests\refactor\run_enum_helper.ps1: the verbs `create-enum-helper` (dry-run, --json, --apply --no-compile-gate --no-backup, --methods, --tostring case) and `helpers-of` are spawned against fixture DBs the engine itself indexes from tests\refactor\fixtures\enumhelper, and every non-compiling Assert of the runner is one test.</summary>
/// <remarks>The 64 non-compile Asserts of the runner's CLI half -> 64 tests (ids = the runner's Assert names, 1:1). The runner's unit-test half (EnumHelperTests.dpr) is the twin DLT.T5cs2.EnumHelperTests. NOT twinned (stay in the runner; redesign: a TDLProcess dcc64 gate on the applied scratch unit and the RoundTrip*.dpr asserters, run only while no HOLD and fewer than 3 compilers are running): the 7 `applied result compiles (dcc64)` Asserts (create-enum-helper apply, case3 negative_ordinal, case9 placement, case8 gate, has_impl_uses gate, ordinals-default gate, multiline-default gate) and the 8 RoundTrip*.dpr compile + round-trip-asserter Asserts (case8, has_impl_uses, ordinals-default, multiline-default: 2 each). Every engine call is a SPAWNED engine with --db on a scratch DB; stderr is dropped where the runner writes 2>$null. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_enum_helper.ps1 CLI-half twin (PARTIAL).</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2EnumHelperCliTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Assert.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per non-compiling Assert of the runner.</summary>
    /// <param name="pId">Assert id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure EnumHelperCliCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.T3s1.Common;

const
  ENGINE_TIMEOUT_MS = 180000;

var
  GRec: TC4Rec;
  GWork: string;
  GDir: string;

procedure Check(const pName: string; pOk: Boolean);
begin
  GRec.Add(pName, pOk, 'FAIL  ' + pName);
end;

function Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TT3.Exe, pArgs, GWork, ENGINE_TIMEOUT_MS);
end;

/// <summary>PowerShell -match (case-insensitive).</summary>
function M(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

/// <summary>Index one file or folder into a scratch DB (the runner's `index X --db D`).</summary>
procedure Idx(const pPath, pDb: string);
begin
  Eng(['index', pPath, '--db', pDb]);
end;

function Db(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
end;

function Fix(const pName: string): string;
begin
  Result:= TPath.Combine(GDir, pName);
end;

function JObj(const pText: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText);
end;

function JVal(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pO is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pO).GetValue(pKey);
    if V <> nil then
      Result:= (if V is TJSONString then V.Value else V.ToString);
  end;
end;

function Slurp(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath);
end;

function Make(const pName: string): string;
begin
  Result:= Db(pName);
  ForceDirectories(Result);  // dl:ok ignored-must-use-result@dd41 -- REVIEWED 2026-12-07 DTEST5C-LINT: best-effort temp-dir create; the write that follows fails loudly if the directory is missing
end;

procedure RunScript;
begin
  // --- 1. simple.pas ---
  var DbSimple: string:= Db('simple.sqlite');
  Idx(Fix('simple.pas'), DbSimple);
  // --- 2. already_has_helper.pas ---
  var DbAlready: string:= Db('already.sqlite');
  Idx(Fix('already_has_helper.pas'), DbAlready);
  // --- 4. interface_only / 5. no_impl_fragment ---
  var DbNoImpl: string:= Db('no_impl.sqlite');
  Idx(Fix('no_impl_fragment.pas'), DbNoImpl);

  // ----- create-enum-helper --json: action=built, edits count -----
  var Json1: TJSONValue:= JObj(Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbSimple, '--json']).StdOut);
  try
    Check('create-enum-helper json: action=built', JVal(Json1, 'action') = 'built');
    Check('create-enum-helper json: qname/file present', (JVal(Json1, 'qname') = 'TColor') and (JVal(Json1, 'file') <> ''));
    Check('create-enum-helper json: edits count = 2', JVal(Json1, 'edits') = '2');
    Check('create-enum-helper json: applied=false (no --apply --no-compile-gate)', JVal(Json1, 'applied') = 'false');
  finally
    Json1.Free;
  end;
  // ----- dry-run (no --json): preview shows the helper decl -----
  var Dry1: string:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbSimple]).StdOut;
  Check('create-enum-helper dry-run mentions TColorHelper', M(Dry1, 'TColorHelper'));

  // ----- --apply --no-backup: writes into a scratch copy -----
  var ApplyDir: string:= Make('apply_simple');
  TFile.Copy(Fix('simple.pas'), TPath.Combine(ApplyDir, 'simple.pas'));
  var ApplyPas: string:= TPath.Combine(ApplyDir, 'simple.pas');
  var DbApply: string:= Db('apply_simple.sqlite');
  Idx(ApplyPas, DbApply);
  var Ap: TDLProcResult:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbApply, '--apply', '--no-compile-gate', '--no-backup']);
  Check('create-enum-helper apply: exit 0', Ap.ExitCode = 0);
  var AppliedSrc: string:= Slurp(ApplyPas);
  Check('create-enum-helper apply: decl inserted', M(AppliedSrc, 'TColorHelper = record helper for TColor'));
  Check('create-enum-helper apply: no .bak written with --no-backup', not TFile.Exists(ApplyPas + '.bak'));

  // ----- idempotency -----
  Idx(ApplyPas, DbApply);
  var BeforeSecond: string:= Slurp(ApplyPas);
  var Second: TDLProcResult:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbApply, '--apply', '--no-compile-gate', '--no-backup', '--json']);
  var Json2: TJSONValue:= JObj(Second.StdOut);
  try
    Check('idempotent 2nd run: action=exists', JVal(Json2, 'action') = 'exists');
    Check('idempotent 2nd run: applied=false', JVal(Json2, 'applied') = 'false');
    Check('idempotent 2nd run: nonzero exit', Second.ExitCode <> 0);
  finally
    Json2.Free;
  end;
  Check('idempotent 2nd run: file byte-identical (no change)', Slurp(ApplyPas) = BeforeSecond);

  // ----- refuse: helper already exists -----
  var Exists1: TDLProcResult:= Eng(['create-enum-helper', '--qname', 'TStatus', '--db', DbAlready, '--json']);
  Check('refuse (exists fixture): nonzero exit', Exists1.ExitCode <> 0);
  var ExistsJson: TJSONValue:= JObj(Eng(['create-enum-helper', '--qname', 'TStatus', '--db', DbAlready, '--json']).StdOut);
  try
    Check('refuse (exists fixture): action=exists', JVal(ExistsJson, 'action') = 'exists');
  finally
    ExistsJson.Free;
  end;

  // ----- refuse: no implementation section -----
  var NoImpl: TDLProcResult:= Eng(['create-enum-helper', '--qname', 'TFlag', '--db', DbNoImpl]);
  Check('refuse (no-impl fixture): nonzero exit', NoImpl.ExitCode <> 0);
  var NoImplJson: TJSONValue:= JObj(Eng(['create-enum-helper', '--qname', 'TFlag', '--db', DbNoImpl, '--json']).StdOut);
  try
    Check('refuse (no-impl fixture): action=no_impl_section', JVal(NoImplJson, 'action') = 'no_impl_section');
  finally
    NoImplJson.Free;
  end;
  Check('refuse (no-impl fixture): message mentions implementation', M(NoImpl.Both, 'implementation'));

  // ----- refuse: TNope not found -----
  var Nope: TDLProcResult:= Eng(['create-enum-helper', '--qname', 'TNope', '--db', DbSimple]);
  Check('not-found: nonzero exit', Nope.ExitCode <> 0);
  Check('not-found: message mentions not found', M(Nope.Both, 'not found'));

  // ----- usage error: missing --qname -----
  Check('usage error: missing --qname exits nonzero', Eng(['create-enum-helper', '--db', DbSimple]).ExitCode <> 0);

  // ----- --methods subset -----
  var DbMethods: string:= Db('methods_subset.sqlite');
  var MethodsDir: string:= Make('methods_subset_src');
  TFile.Copy(Fix('simple.pas'), TPath.Combine(MethodsDir, 'simple.pas'));
  Idx(MethodsDir, DbMethods);
  var SubsetDry: string:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbMethods, '--methods', 'tobyte,frombyte']).StdOut;
  Check('methods subset: ToByte present', M(SubsetDry, 'function ToByte'));
  Check('methods subset: FromByte present', M(SubsetDry, 'class function FromByte'));
  Check('methods subset: ToString absent', not M(SubsetDry, 'function ToString'));

  // ----- --tostring case -----
  var DbCase: string:= Db('tostring_case.sqlite');
  var CaseDir: string:= Make('tostring_case_src');
  TFile.Copy(Fix('simple.pas'), TPath.Combine(CaseDir, 'simple.pas'));
  Idx(CaseDir, DbCase);
  var CaseDry: string:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbCase, '--methods', 'tostring', '--tostring', 'case']).StdOut;
  Check('tostring=case: emits case statement', M(CaseDry, 'case Self of'));
  Check('tostring=case: no RTTI GetEnumName', not M(CaseDry, 'GetEnumName'));

  // ----- helpers-of -----
  var HoJson: TJSONValue:= JObj(Eng(['helpers-of', 'TStatus', '--db', DbAlready, '--json']).StdOut);
  try
    var HoArr: TJSONArray:= (if HoJson is TJSONArray then TJSONArray(HoJson) else nil);
    Check('helpers-of json: at least one edge', (HoArr <> nil) and (HoArr.Count >= 1));
    Check('helpers-of json: helper/target/unit fields', (HoArr <> nil) and (HoArr.Count >= 1) and (JVal(HoArr.Items[0], 'helper') <> '')
      and (JVal(HoArr.Items[0], 'target') = 'TStatus') and (JVal(HoArr.Items[0], 'unit') <> ''));
  finally
    HoJson.Free;
  end;
  Check('helpers-of text: mentions TStatusHelper', M(Eng(['helpers-of', 'TStatus', '--db', DbAlready]).StdOut, 'TStatusHelper'));
  var HoNone: TDLProcResult:= Eng(['helpers-of', 'TColor', '--db', DbSimple, '--json']);
  var HoNoneJson: TJSONValue:= JObj(HoNone.StdOut);
  try
    Check('helpers-of json: no edges for TColor in simple db', (HoNoneJson = nil) or ((HoNoneJson is TJSONArray) and (TJSONArray(HoNoneJson).Count = 0)));
  finally
    HoNoneJson.Free;
  end;
  Check('helpers-of: exit 0 even with zero edges', HoNone.ExitCode = 0);

  // ----- case 2: explicit_ordinals.pas -----
  var DbOrdinals: string:= Db('explicit_ordinals.sqlite');
  Idx(Fix('explicit_ordinals.pas'), DbOrdinals);
  var OrdinalsDry: string:= Eng(['create-enum-helper', '--qname', 'TSpec', '--db', DbOrdinals]).StdOut;
  Check('case2 explicit_ordinals: FromByte maps Ord(sp_Double) -> sp_Double', M(OrdinalsDry, 'Ord\(sp_Double\):\s*Result\s*:=\s*sp_Double;'));
  Check('case2 explicit_ordinals: else = first member (sp_Undefined)', M(OrdinalsDry, '(?s)case AValue of.*else\s*\r?\n\s*Result := sp_Undefined;'));
  Check('simple enum: FromByte keeps the plain Byte selector (no Integer widening)',
    M(Dry1, 'FromByte\(const AValue: Byte\)') and not M(Dry1, 'case Integer\(AValue\)'));
  Check('case2 explicit_ordinals: ToInteger returns Ord(Self)', M(OrdinalsDry, '(?s)function TSpecHelper\.ToInteger: Integer;.*Result := Ord\(Self\);'));

  // ----- case 3: NegativeOrdinal.pas -----
  var DbNeg: string:= Db('negative_ordinal.sqlite');
  var NegSrcDir: string:= Make('negative_ordinal_src');
  TFile.Copy(Fix('NegativeOrdinal.pas'), TPath.Combine(NegSrcDir, 'NegativeOrdinal.pas'));
  var NegPas: string:= TPath.Combine(NegSrcDir, 'NegativeOrdinal.pas');
  Idx(NegSrcDir, DbNeg);
  var NegDry: string:= Eng(['create-enum-helper', '--qname', 'TTEST', '--db', DbNeg]).StdOut;
  Check('case3 negative_ordinal: case has arm for Elem1 (real member, incl. negative ordinal)', M(NegDry, 'Ord\(Elem1\):\s*Result\s*:=\s*Elem1;'));
  Check('case3 negative_ordinal: case over real members (Elem2)', M(NegDry, 'Ord\(Elem2\):\s*Result\s*:=\s*Elem2;'));
  Check('case3 negative_ordinal: case over real members (Elem3)', M(NegDry, 'Ord\(Elem3\):\s*Result\s*:=\s*Elem3;'));
  Check('case3 negative_ordinal: else = first member (Elem1)', M(NegDry, '(?s)case AValue of.*else\s*\r?\n\s*Result := Elem1;'));
  Check('case3 negative_ordinal: no ShortInt variant text', not M(NegDry, 'ShortInt'));
  Check('case3 negative_ordinal: FromByte selector widened to Integer (E1012 fix)',
    M(NegDry, '(?s)FromByte\(const AValue: Byte\): TTEST;\s*begin\s*case Integer\(AValue\) of'));
  Check('case3 negative_ordinal: FromInteger keeps the plain selector',
    M(NegDry, '(?s)FromInteger\(const AValue: Integer\): TTEST;\s*begin\s*case AValue of'));
  Eng(['create-enum-helper', '--qname', 'TTEST', '--db', DbNeg, '--apply', '--no-compile-gate', '--no-backup', '--tostring', 'case']);
  var NegApplied: string:= Slurp(NegPas);
  Check('case3 negative_ordinal: applied text has no ShortInt variant', not M(NegApplied, 'ShortInt'));
  var NegHelperBlock: string:= Copy(NegApplied, Pos('{ TTESTHelper }', NegApplied), MaxInt);
  Check('case3 negative_ordinal: generated helper block has no source-ordinal literal (-2)', not M(NegHelperBlock, '-2'));

  // ----- case 5: doc_interleaved.pas -----
  var DbDoc: string:= Db('doc_interleaved.sqlite');
  Idx(Fix('doc_interleaved.pas'), DbDoc);
  var DocJson: TJSONValue:= JObj(Eng(['create-enum-helper', '--qname', 'TStage', '--db', DbDoc, '--json']).StdOut);
  try
    Check('case5 doc_interleaved: action=built', JVal(DocJson, 'action') = 'built');
  finally
    DocJson.Free;
  end;
  var DocDry: string:= Eng(['create-enum-helper', '--qname', 'TStage', '--db', DbDoc]).StdOut;
  Check('case5 doc_interleaved: FromByte has stPending arm', M(DocDry, 'Ord\(stPending\):\s*Result\s*:=\s*stPending;'));
  Check('case5 doc_interleaved: FromByte has stRunning arm', M(DocDry, 'Ord\(stRunning\):\s*Result\s*:=\s*stRunning;'));
  Check('case5 doc_interleaved: FromByte has stDone arm', M(DocDry, 'Ord\(stDone\):\s*Result\s*:=\s*stDone;'));
  Check('case5 doc_interleaved: exactly 3 real members (no noise members; FromByte+FromInteger = 6 arms)',
    TRegEx.Matches(DocDry, 'Ord\(st\w+\):', [roIgnoreCase]).Count = 6);  // dl:ok magic-literal@f838 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test

  // ----- case 7: descriptions_reuse.pas -----
  var DbDesc: string:= Db('descriptions_reuse.sqlite');
  Idx(Fix('descriptions_reuse.pas'), DbDesc);
  var DescDry: string:= Eng(['create-enum-helper', '--qname', 'TSignalColor', '--db', DbDesc]).StdOut;
  Check('case7 descriptions_reuse: ToDescription declared', M(DescDry, 'function ToDescription: string;'));
  Check('case7 descriptions_reuse: body indexes TSignalColorDescriptions', M(DescDry, 'Result := TSignalColorDescriptions\[Self\];'));

  // ----- case 9: placement -----
  var DbPlace: string:= Db('placement_interface_only.sqlite');
  var PlaceSrcDir: string:= Make('placement_interface_only_src');
  TFile.Copy(Fix('interface_only.pas'), TPath.Combine(PlaceSrcDir, 'InterfaceOnly.pas'));
  var PlacePas: string:= TPath.Combine(PlaceSrcDir, 'InterfaceOnly.pas');
  Idx(PlaceSrcDir, DbPlace);
  Eng(['create-enum-helper', '--qname', 'TSignal', '--db', DbPlace, '--apply', '--no-compile-gate', '--no-backup']);
  var PlacedSrc: string:= Slurp(PlacePas);
  Check('case9 placement: decl inserted immediately after enum decl (same type section)',
    M(PlacedSrc, '(?s)TSignal = \(sgRed, sgYellow, sgGreen\);\s*\r?\n\s*\r?\n\s*TSignalHelper = record helper for TSignal'));
  Check('case9 placement: bodies land right after ''implementation'' (populates empty impl)',
    M(PlacedSrc, '(?s)implementation\s*\r?\n\s*\r?\n\s*uses System\.TypInfo;\s*\r?\n\s*\r?\n\s*\{ TSignalHelper \}'));

  // ----- case 10: CLI/IDE parity -----
  var DbParity: string:= Db('parity.sqlite');
  Idx(Fix('simple.pas'), DbParity);
  var Parity1: string:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbParity]).StdOut;
  var Parity2: string:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbParity]).StdOut;
  Check('case10 parity: repeated Build calls produce identical dry-run text', Parity1 = Parity2);
  var ParityJson1: string:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbParity, '--json']).StdOut;
  var ParityJson2: string:= Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbParity, '--json']).StdOut;
  Check('case10 parity: repeated Build calls produce identical json', ParityJson1 = ParityJson2);

  // ----- case 8 gate (apply only; the dcc64 compile and run stay in the runner) -----
  var GateDir: string:= Make('gate_simple');
  TFile.Copy(Fix('simple.pas'), TPath.Combine(GateDir, 'simple.pas'));
  var GatePas: string:= TPath.Combine(GateDir, 'simple.pas');
  var DbGate: string:= Db('gate_simple.sqlite');
  Idx(GatePas, DbGate);
  Check('case8 gate: create-enum-helper apply exit 0',
    Eng(['create-enum-helper', '--qname', 'TColor', '--db', DbGate, '--apply', '--no-compile-gate', '--no-backup']).ExitCode = 0);

  // ----- has_impl_uses -----
  var ImplDir: string:= Make('gate_has_impl_uses');
  TFile.Copy(Fix('HasImplUses.pas'), TPath.Combine(ImplDir, 'HasImplUses.pas'));
  var ImplPas: string:= TPath.Combine(ImplDir, 'HasImplUses.pas');
  var DbImpl: string:= Db('gate_has_impl_uses.sqlite');
  Idx(ImplPas, DbImpl);
  var ImplAp: TDLProcResult:= Eng(['create-enum-helper', '--qname', 'TShade', '--db', DbImpl, '--apply', '--no-compile-gate', '--no-backup']);
  Check('has_impl_uses gate: create-enum-helper apply exit 0', ImplAp.ExitCode = 0);
  var ImplApplied: string:= Slurp(ImplPas);
  Check('has_impl_uses gate: System.TypInfo merged into the EXISTING uses clause', M(ImplApplied, 'uses\s*\r?\n\s*System\.SysUtils\s*,\s*System\.TypInfo;'));
  Check('has_impl_uses gate: exactly ONE implementation uses clause (no duplicate)', TRegEx.Matches(ImplApplied, '^uses\s*$', [roMultiLine, roIgnoreCase]).Count = 1);

  // ----- ordinals-default (auto-fallback) -----
  var OdDir: string:= Make('gate_ordinals_default');
  TFile.Copy(Fix('explicit_ordinals.pas'), TPath.Combine(OdDir, 'ExplicitOrdinals.pas'));
  var OdPas: string:= TPath.Combine(OdDir, 'ExplicitOrdinals.pas');
  var DbOd: string:= Db('gate_ordinals_default.sqlite');
  Idx(OdPas, DbOd);
  var OdAp: TDLProcResult:= Eng(['create-enum-helper', '--qname', 'TSpec', '--db', DbOd, '--apply', '--no-compile-gate', '--no-backup']);
  Check('ordinals-default gate: create-enum-helper apply exit 0', OdAp.ExitCode = 0);
  var OdApplied: string:= Slurp(OdPas);
  Check('ordinals-default gate: auto-fell-back to case-mode (no GetEnumName in applied text)', not M(OdApplied, 'GetEnumName'));
  Check('ordinals-default gate: no System.TypInfo uses clause added (NeedsTypInfo=False)', not M(OdApplied, 'System\.TypInfo'));

  // ----- multiline-default (auto-fallback) -----
  var MlDir: string:= Make('gate_multiline_default');
  TFile.Copy(Fix('MultiLineOrdinals.pas'), TPath.Combine(MlDir, 'MultiLineOrdinals.pas'));
  var MlPas: string:= TPath.Combine(MlDir, 'MultiLineOrdinals.pas');
  var DbMl: string:= Db('gate_multiline_default.sqlite');
  Idx(MlPas, DbMl);
  var MlAp: TDLProcResult:= Eng(['create-enum-helper', '--qname', 'TStage', '--db', DbMl, '--apply', '--no-compile-gate', '--no-backup']);
  Check('multiline-default gate: create-enum-helper apply exit 0', MlAp.ExitCode = 0);
  var MlApplied: string:= Slurp(MlPas);
  Check('multiline-default gate: auto-fell-back to case-mode (no GetEnumName in applied text)', not M(MlApplied, 'GetEnumName'));
  Check('multiline-default gate: no System.TypInfo uses clause added (NeedsTypInfo=False)', not M(MlApplied, 'System\.TypInfo'));
end;

procedure TDLT5cs2EnumHelperCliTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GWork:= TDLTemp.NewTestDir('TDLT5cs2EnumHelperCliTest', 'script');
  GDir:= TDLPaths.Repo('tests\refactor\fixtures\enumhelper');
  RunScript;
end;

procedure TDLT5cs2EnumHelperCliTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2EnumHelperCliTest.EnumHelperCliCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('EnumHelperCliCheck', [
    'create-enum-helper json: action=built',
    'create-enum-helper json: qname/file present',
    'create-enum-helper json: edits count = 2',
    'create-enum-helper json: applied=false (no --apply --no-compile-gate)',
    'create-enum-helper dry-run mentions TColorHelper',
    'create-enum-helper apply: exit 0',
    'create-enum-helper apply: decl inserted',
    'create-enum-helper apply: no .bak written with --no-backup',
    'idempotent 2nd run: action=exists',
    'idempotent 2nd run: applied=false',
    'idempotent 2nd run: nonzero exit',
    'idempotent 2nd run: file byte-identical (no change)',
    'refuse (exists fixture): nonzero exit',
    'refuse (exists fixture): action=exists',
    'refuse (no-impl fixture): nonzero exit',
    'refuse (no-impl fixture): action=no_impl_section',
    'refuse (no-impl fixture): message mentions implementation',
    'not-found: nonzero exit',
    'not-found: message mentions not found',
    'usage error: missing --qname exits nonzero',
    'methods subset: ToByte present',
    'methods subset: FromByte present',
    'methods subset: ToString absent',
    'tostring=case: emits case statement',
    'tostring=case: no RTTI GetEnumName',
    'helpers-of json: at least one edge',
    'helpers-of json: helper/target/unit fields',
    'helpers-of text: mentions TStatusHelper',
    'helpers-of json: no edges for TColor in simple db',
    'helpers-of: exit 0 even with zero edges',
    'case2 explicit_ordinals: FromByte maps Ord(sp_Double) -> sp_Double',
    'case2 explicit_ordinals: else = first member (sp_Undefined)',
    'simple enum: FromByte keeps the plain Byte selector (no Integer widening)',
    'case2 explicit_ordinals: ToInteger returns Ord(Self)',
    'case3 negative_ordinal: case has arm for Elem1 (real member, incl. negative ordinal)',
    'case3 negative_ordinal: case over real members (Elem2)',
    'case3 negative_ordinal: case over real members (Elem3)',
    'case3 negative_ordinal: else = first member (Elem1)',
    'case3 negative_ordinal: no ShortInt variant text',
    'case3 negative_ordinal: FromByte selector widened to Integer (E1012 fix)',
    'case3 negative_ordinal: FromInteger keeps the plain selector',
    'case3 negative_ordinal: applied text has no ShortInt variant',
    'case3 negative_ordinal: generated helper block has no source-ordinal literal (-2)',
    'case5 doc_interleaved: action=built',
    'case5 doc_interleaved: FromByte has stPending arm',
    'case5 doc_interleaved: FromByte has stRunning arm',
    'case5 doc_interleaved: FromByte has stDone arm',
    'case5 doc_interleaved: exactly 3 real members (no noise members; FromByte+FromInteger = 6 arms)',
    'case7 descriptions_reuse: ToDescription declared',
    'case7 descriptions_reuse: body indexes TSignalColorDescriptions',
    'case9 placement: decl inserted immediately after enum decl (same type section)',
    'case9 placement: bodies land right after ''implementation'' (populates empty impl)',
    'case10 parity: repeated Build calls produce identical dry-run text',
    'case10 parity: repeated Build calls produce identical json',
    'case8 gate: create-enum-helper apply exit 0',
    'has_impl_uses gate: create-enum-helper apply exit 0',
    'has_impl_uses gate: System.TypInfo merged into the EXISTING uses clause',
    'has_impl_uses gate: exactly ONE implementation uses clause (no duplicate)',
    'ordinals-default gate: create-enum-helper apply exit 0',
    'ordinals-default gate: auto-fell-back to case-mode (no GetEnumName in applied text)',
    'ordinals-default gate: no System.TypInfo uses clause added (NeedsTypInfo=False)',
    'multiline-default gate: create-enum-helper apply exit 0',
    'multiline-default gate: auto-fell-back to case-mode (no GetEnumName in applied text)',
    'multiline-default gate: no System.TypInfo uses clause added (NeedsTypInfo=False)'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2EnumHelperCliTest);

end.
