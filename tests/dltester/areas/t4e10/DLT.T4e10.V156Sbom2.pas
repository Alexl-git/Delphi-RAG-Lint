unit DLT.T4e10.V156Sbom2;

/// <summary>Twin of run_v156_SBOM2.ps1: lane SBOM-2 (G-49 slice 2), `drag-lint sbom --map` (detailed linker MAP: linked yes / partial / no per component and unit) and `--bsi` (BSI TR-03183-2 fields; what cannot be filled is named in drag-lint:bsi:unfilled, never invented), with positive controls M1/M2/B1/B2, refusals M4/B4, the purl-case check of the catalogue and CycloneDX 1.6 schema validation.</summary>
/// <remarks>The runner never compiles anything; the twin neither. Schema validation (Test-Json -SchemaFile) is done by a spawned pwsh exactly like the runner, on the schema bundle the runner builds (spdx ref inlined, jsf signature ref replaced). 47 checks -> 47 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_SBOM2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V156Sbom2Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10Sbom2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Process,
  DLT.Paths,
  DLT.T4e10.Common;

const
  C_SETUP_P = 'setup: project fixture indexed';
  C_SETUP_L = 'setup: library fixture indexed';
  C_MAPFIX = 'map: detailed segment list present, names AppMain / SharedUnit / SbomApp';
  C_M_EXIT = 'M exit 0';
  C_M_JSON = 'M stdout parses as JSON';
  C_M_SCHEMA = 'M SCHEMA valid against the vendored CycloneDX 1.6 schema';
  C_M_SIX = 'M the six components are all still there (nothing dropped)';
  C_M_META = 'M metadata names the map file and says MAP input was read';
  C_M_APP = 'M application: linked = yes, its three units linked, none not linked';
  C_M_RTL = 'M RTL: partial; System + SysInit linked, System.FixRtl NOT linked';
  C_M_SPR = 'M Spring4D: linked = no, its unit listed as not linked, component kept';
  C_M_NO = 'M Acme directory and the sourceless units: linked = no';
  C_M_EXTRA = 'M units the MAP names that no indexed source reaches are listed (System.SysUtils); closure units are not';
  C_M_NOTE = 'M stderr NOTE counts the not-linked units';
  C_M_COMP = 'M the document still says what the MAP cannot see (compositions incomplete)';
  C_M1_SETUP = 'M1 setup: the lines of M=SharedUnit were removed';
  C_M1_EXIT = 'M1 exit 0, parses';
  C_M1_FLIP = 'M1 SharedUnit flips to not linked, the application to partial';
  C_M2_EXIT = 'M2 exit 0, parses';
  C_M2_FLIP = 'M2 an extra M=AcmeGrid segment flips the Acme directory to partial';
  C_M3 = 'M3 no --map: exit 0, no linked / notLinkedUnit property anywhere';
  C_M4_NONE = 'M4 a MAP that does not exist: exit 1, named, no document';
  C_M4_SHORT = 'M4 a MAP without the detailed segment list: exit 1, says so, no document';
  C_M4_NOVAL = 'M4 --map without a value: usage, exit 2';
  C_B_EXIT = 'B exit 0';
  C_B_JSON = 'B stdout parses as JSON';
  C_B_SCHEMA = 'B SCHEMA valid against the vendored CycloneDX 1.6 schema';
  C_B_PROF = 'B metadata names the profile';
  C_B_CREATOR = 'B SBOM creator: metadata.authors name + email';
  C_B_APP = 'B application: SHA-512, version, filename / executable / archive / structured';
  C_B_LIC = 'B application licence is unfilled with a reason, none invented';
  C_B_RTL = 'B RTL: supplier, version and licence filled from the catalogue, so NOT in the unfilled list';
  C_B_RTLF = 'B RTL: no deployable file of its own: filename and hash are unfilled with the reason';
  C_B_ACME = 'B Acme (no catalogue row): no supplier object invented, supplier / version / licence unfilled';
  C_B_CNT = 'B the unfilled count in the metadata equals the unfilled properties in the document';
  C_B_ERR = 'B stderr summarises the unfilled fields';
  C_B_MAP = 'B --map still applies together with --bsi';
  C_B1_EXIT = 'B1 exit 0, parses';
  C_B1_SCHEMA = 'B1 SCHEMA valid against the vendored CycloneDX 1.6 schema';
  C_B1_HASH = 'B1 without --exe the application has no hash, and says why';
  C_B1_VER = 'B1 without --app-version no version is invented';
  C_B2 = 'B2 without --creator the SBOM creator is unfilled, metadata.authors is absent';
  C_B5 = 'B5 a --exe without an MZ header: filename and hash filled, executable / archive / structured NOT claimed';
  C_B3 = 'B3 the plain document (no --bsi) has no bsi properties, and keeps the "unknown supplier" component';
  C_B4_CR = 'B4 --creator without a value: usage, exit 2';
  C_B4_EM = 'B4 --creator-email that is not an address: exit 2, named, no document';
  C_B6 = 'B6 github/bitbucket purls are lowercase (purl spec: type, namespace and name)';

  REF_RTL = 'lib:embarcadero-rtl';
  REF_SPRING = 'lib:spring4d';
  REF_DX = 'lib:devexpress-vcl';
  REF_ACME = 'unknown-dir:libs/AcmeWidgets';
  REF_VENDOR = 'unknown-dir:proj/vendor';
  REF_NOSRC = 'unknown-unit:NoSrcLib';
  ENGINE_TIMEOUT_MS = 300000;
  MZ_HEADER: array[0..7] of Byte = ($4D, $5A, $90, 0, 3, 0, 0, 0);
  SHORT_MAP_LINES = 8;
  EXPECT_COMPONENTS = 6;

function Ids: TArray<string>;
begin
  Result:= [C_SETUP_P, C_SETUP_L, C_MAPFIX, C_M_EXIT, C_M_JSON, C_M_SCHEMA, C_M_SIX, C_M_META, C_M_APP, C_M_RTL, C_M_SPR, C_M_NO,
    C_M_EXTRA, C_M_NOTE, C_M_COMP, C_M1_SETUP, C_M1_EXIT, C_M1_FLIP, C_M2_EXIT, C_M2_FLIP, C_M3, C_M4_NONE, C_M4_SHORT, C_M4_NOVAL,
    C_B_EXIT, C_B_JSON, C_B_SCHEMA, C_B_PROF, C_B_CREATOR, C_B_APP, C_B_LIC, C_B_RTL, C_B_RTLF, C_B_ACME, C_B_CNT, C_B_ERR, C_B_MAP,
    C_B1_EXIT, C_B1_SCHEMA, C_B1_HASH, C_B1_VER, C_B2, C_B5, C_B3, C_B4_CR, C_B4_EM, C_B6];
end;

type
  /// <summary>Per-run state: scratch paths, parsed documents (owned), the engine call and the document helpers.</summary>
  TSb = class
  strict private
    FDocs: TObjectList<TJSONValue>;
  public
    Work, ProjDb, LibDb, Dproj, Deliv, Map, Pe, Bundle: string;
    constructor Create;
    destructor Destroy; override;
    function Run(const pArgs: array of string): TDLProcResult;
    function SbomRun(const pMore: array of string): TDLProcResult;
    function Doc(const pR: TDLProcResult): TJSONValue;
    function Schema(const pR: TDLProcResult; const pTag: string): Boolean;
  end;

constructor TSb.Create;
begin
  inherited Create;
  FDocs:= TObjectList<TJSONValue>.Create(True);
end;

destructor TSb.Destroy;
begin
  FDocs.Free;
  inherited Destroy;
end;

function TSb.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, Work, ENGINE_TIMEOUT_MS);
end;

function TSb.SbomRun(const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb];
  for var X: string in pMore do
    A:= A + [X];
  Result:= Run(A);
end;

function TSb.Doc(const pR: TDLProcResult): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pR.StdOut);
  if Result <> nil then
    FDocs.Add(Result);
end;

function TSb.Schema(const pR: TDLProcResult; const pTag: string): Boolean;
begin
  var F: string:= TPath.Combine(Work, 'schema-' + pTag + '.json');
  TFile.WriteAllText(F, pR.StdOut, TUTF8Encoding.Create(False));
  var S: string:= '$ok = $false; try { $ok = Test-Json -Json ([IO.File]::ReadAllText(''' + F + ''')) -SchemaFile ''' + Bundle +
    ''' -ErrorAction Stop } catch { }; "RESULT=$ok"';
  Result:= TT4e10.Pwsh(S).Contains('RESULT=True');
end;

function JS(pO: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pO = nil then
    Exit;
  var V: TJSONValue:= pO.FindValue(pPath);
  if (V <> nil) and (V is TJSONString) then
    Result:= TJSONString(V).Value;
end;

function Absent(pO: TJSONValue; const pPath: string): Boolean;
begin
  var V: TJSONValue:= nil;
  if pO <> nil then
    V:= pO.FindValue(pPath);
  Result:= (V = nil) or (V is TJSONNull);
end;

function Cnt(pO: TJSONValue; const pPath: string): Integer;
begin
  Result:= 0;
  if pO = nil then
    Exit;
  var V: TJSONValue:= pO.FindValue(pPath);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

function PropRaw(pO: TJSONValue; const pName: string): TArray<string>;
begin
  Result:= nil;
  if pO = nil then
    Exit;
  var A: TJSONValue:= pO.FindValue('properties');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(JS(E, 'name'), pName) then
        Result:= Result + [JS(E, 'value')];
end;

function PV(pO: TJSONValue; const pName: string): TArray<string>;
begin
  Result:= PropRaw(pO, 'drag-lint:' + pName);
end;

function Comp(pJ: TJSONValue; const pRef: string): TJSONValue;
begin
  Result:= nil;
  var A: TJSONValue:= pJ.FindValue('components');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(JS(E, 'bom-ref'), pRef) then
        Exit(E);
end;

function Joined(const pA: TArray<string>): string;
begin
  Result:= string.Join('|', pA);
end;

function Same(const pA, pB: TArray<string>): Boolean;
begin
  Result:= SameText(Joined(pA), Joined(pB));
end;

function Sorted(const pA: TArray<string>): TArray<string>;
begin
  Result:= Copy(pA);
  TArray.Sort<string>(Result, TIStringComparer.Ordinal);
end;

function Has(const pA: TArray<string>; const pVal: string): Boolean;
begin
  Result:= False;
  for var S: string in pA do
    if SameText(S, pVal) then
      Exit(True);
end;

function HasRx(const pA: TArray<string>; const pPat: string): Boolean;
begin
  Result:= False;
  for var S: string in pA do
    if C4Rx(S, pPat) then
      Exit(True);
end;

function Pv1(pO: TJSONValue; const pName: string): string;
begin
  var A: TArray<string>:= PV(pO, pName);
  Result:= (if Length(A) > 0 then A[0] else '');
end;

function FileProp(pO: TJSONValue; const pName: string): string;
begin
  var A: TArray<string>:= PropRaw(pO, pName);
  Result:= (if Length(A) > 0 then A[0] else '');
end;

function Detail(const pR: TDLProcResult): string;
begin
  Result:= 'exit ' + pR.ExitCode.ToString + ' ' + TT4e10.OneLine(pR.StdErr);
end;

function MakeBundle(const pSchemaDir, pOut: string): Boolean;
begin
  var S: string:= '$spdx = [IO.File]::ReadAllText(''' + TPath.Combine(pSchemaDir, 'spdx.schema.json') + ''') | ConvertFrom-Json | ForEach-Object { $_ }; ' +
    '$enum = ''"type": "string", "enum": '' + (ConvertTo-Json @($spdx.enum) -Compress); ' +
    '$text = [IO.File]::ReadAllText(''' + TPath.Combine(pSchemaDir, 'bom-1.6.schema.json') + '''); ' +
    '$text = $text.Replace(''"$ref": "spdx.schema.json"'', $enum).Replace(''"$ref": "jsf-0.82.schema.json#/definitions/signature"'', ''"type": "object"''); ' +
    '[IO.File]::WriteAllText(''' + pOut + ''', $text); "RESULT=" + (Get-Command Test-Json -ErrorAction SilentlyContinue).Name';
  Result:= TT4e10.Pwsh(S).Contains('RESULT=Test-Json');
end;

procedure SetupMapChecks(pRec: TC4Rec; pSb: TSb; const pLines: TArray<string>);
begin
  var R: TDLProcResult:= pSb.SbomRun(['--map', pSb.Map]);
  pRec.Add(C_M_EXIT, R.ExitCode = 0, Detail(R));
  var J: TJSONValue:= pSb.Doc(R);
  pRec.Add(C_M_JSON, J <> nil);
  if J <> nil then
  begin
    pRec.Add(C_M_SCHEMA, pSb.Schema(R, 'm'));
    pRec.Add(C_M_SIX, Cnt(J, 'components') = EXPECT_COMPONENTS, Cnt(J, 'components').ToString);
    var Meta: TJSONValue:= J.FindValue('metadata');
    pRec.Add(C_M_META, Has(PV(Meta, 'sbom:map'), 'SbomApp.map') and C4Rx(Joined(PV(Meta, 'sbom:scope')), 'linker MAP'));
    var App: TJSONValue:= J.FindValue('metadata.component');
    pRec.Add(C_M_APP, Has(PV(App, 'linked'), 'yes') and Same(Sorted(PV(App, 'linkedUnit')), ['AppMain', 'SbomApp', 'SharedUnit']) and
      (Length(PV(App, 'notLinkedUnit')) = 0), Joined(PV(App, 'linked')) + ' ' + Joined(PV(App, 'linkedUnit')));
    var Rtl: TJSONValue:= Comp(J, REF_RTL);
    pRec.Add(C_M_RTL, Has(PV(Rtl, 'linked'), 'partial') and Same(Sorted(PV(Rtl, 'linkedUnit')), ['SysInit', 'System']) and
      Same(PV(Rtl, 'notLinkedUnit'), ['System.FixRtl']), Joined(PV(Rtl, 'linked')) + ' / ' + Joined(PV(Rtl, 'linkedUnit')) + ' / ' +
      Joined(PV(Rtl, 'notLinkedUnit')));
    var Spr: TJSONValue:= Comp(J, REF_SPRING);
    pRec.Add(C_M_SPR, Has(PV(Spr, 'linked'), 'no') and Same(PV(Spr, 'notLinkedUnit'), ['Spring.FixBase']) and
      (Length(PV(Spr, 'linkedUnit')) = 0), Joined(PV(Spr, 'linked')) + ' ' + Joined(PV(Spr, 'notLinkedUnit')));
    pRec.Add(C_M_NO, Has(PV(Comp(J, REF_ACME), 'linked'), 'no') and Has(PV(Comp(J, REF_DX), 'linked'), 'no') and
      Has(PV(Comp(J, REF_NOSRC), 'linked'), 'no') and Has(PV(Comp(J, REF_VENDOR), 'linked'), 'no'));
    var Extra: TArray<string>:= PV(Meta, 'sbom:mapUnitNotInClosure');
    pRec.Add(C_M_EXTRA, Has(Extra, 'System.SysUtils') and (not Has(Extra, 'AppMain')) and (not Has(Extra, 'System')),
      Length(Extra).ToString + ' listed');
    pRec.Add(C_M_NOTE, C4Rx(R.StdErr, 'not linked'), TT4e10.OneLine(R.StdErr));
    pRec.Add(C_M_COMP, SameText(JS(J, 'compositions[0].aggregate'), 'incomplete'));
  end;
  // M1 / M2: the MAP decides
  var NoShared: string:= TPath.Combine(pSb.Work, 'noshared.map');
  var Kept: TArray<string>:= nil;
  for var L: string in pLines do
    if not C4Rx(L, 'M=SharedUnit\s') then
      Kept:= Kept + [L];
  TFile.WriteAllLines(NoShared, Kept, TUTF8Encoding.Create(False));
  pRec.Add(C_M1_SETUP, Length(TFile.ReadAllLines(NoShared)) < Length(pLines));
  R:= pSb.SbomRun(['--map', NoShared]);
  var J1: TJSONValue:= pSb.Doc(R);
  pRec.Add(C_M1_EXIT, (R.ExitCode = 0) and (J1 <> nil), Detail(R));
  if J1 <> nil then
  begin
    var App1: TJSONValue:= J1.FindValue('metadata.component');
    pRec.Add(C_M1_FLIP, Has(PV(App1, 'linked'), 'partial') and Same(PV(App1, 'notLinkedUnit'), ['SharedUnit']) and
      Same(Sorted(PV(App1, 'linkedUnit')), ['AppMain', 'SbomApp']), Joined(PV(App1, 'linked')) + ' ' + Joined(PV(App1, 'notLinkedUnit')));
  end;
  var AcmeMap: string:= TPath.Combine(pSb.Work, 'acme.map');
  var Idx: Integer:= -1;
  for var K: Integer:= 0 to High(pLines) do
    if (Idx < 0) and C4Rx(pLines[K], 'M=SharedUnit\s') then
      Idx:= K;
  var Out2: TArray<string>:= nil;
  for var K: Integer:= 0 to High(pLines) do
  begin
    Out2:= Out2 + [pLines[K]];
    if K = Idx then
      Out2:= Out2 + [pLines[K].Replace('M=SharedUnit', 'M=AcmeGrid')];
  end;
  TFile.WriteAllLines(AcmeMap, Out2, TUTF8Encoding.Create(False));
  R:= pSb.SbomRun(['--map', AcmeMap]);
  var J2: TJSONValue:= pSb.Doc(R);
  pRec.Add(C_M2_EXIT, (R.ExitCode = 0) and (J2 <> nil), Detail(R));
  if J2 <> nil then
  begin
    var A: TJSONValue:= Comp(J2, REF_ACME);
    pRec.Add(C_M2_FLIP, Has(PV(A, 'linked'), 'partial') and Same(PV(A, 'linkedUnit'), ['AcmeGrid']) and
      Same(PV(A, 'notLinkedUnit'), ['AcmeCore']), Joined(PV(A, 'linked')) + ' ' + Joined(PV(A, 'linkedUnit')));
  end;
end;

procedure RefusalChecks(pRec: TC4Rec; pSb: TSb; const pLines: TArray<string>);
begin
  var R: TDLProcResult:= pSb.SbomRun([]);
  var J3: TJSONValue:= pSb.Doc(R);
  pRec.Add(C_M3, (R.ExitCode = 0) and (J3 <> nil) and (not C4Rx(R.StdOut, 'drag-lint:linked')) and (not C4Rx(R.StdOut, 'notLinkedUnit')));
  R:= pSb.SbomRun(['--map', TPath.Combine(pSb.Work, 'none.map')]);
  pRec.Add(C_M4_NONE, (R.ExitCode = 1) and C4Rx(R.StdErr, 'none\.map') and (R.StdOut.Trim = ''), Detail(R));
  var ShortMap: string:= TPath.Combine(pSb.Work, 'segments-only.map');
  TFile.WriteAllLines(ShortMap, Copy(pLines, 0, SHORT_MAP_LINES), TUTF8Encoding.Create(False));
  R:= pSb.SbomRun(['--map', ShortMap]);
  pRec.Add(C_M4_SHORT, (R.ExitCode = 1) and C4Rx(R.StdErr, 'Detailed map of segments') and (R.StdOut.Trim = ''), Detail(R));
  R:= pSb.SbomRun(['--map']);
  pRec.Add(C_M4_NOVAL, (R.ExitCode = 2) and C4Rx(R.StdErr, '--map'), Detail(R));
end;

function UnfilledSum(pJ: TJSONValue): Integer;
begin
  Result:= Length(PV(pJ.FindValue('metadata.component'), 'bsi:unfilled')) + Length(PV(pJ.FindValue('metadata'), 'bsi:unfilled'));
  var A: TJSONValue:= pJ.FindValue('components');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      Result:= Result + Length(PV(E, 'bsi:unfilled'));
end;

procedure BsiChecks(pRec: TC4Rec; pSb: TSb);  // dl:ok cyclomatic-complexity@268a -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  var R: TDLProcResult:= pSb.SbomRun(['--bsi', '--exe', pSb.Pe, '--app-version', '1.2.3', '--creator', 'Test Maker', '--creator-email',
    'sbom@example.org', '--map', pSb.Map]);
  pRec.Add(C_B_EXIT, R.ExitCode = 0, Detail(R));
  var Jb: TJSONValue:= pSb.Doc(R);
  pRec.Add(C_B_JSON, Jb <> nil);
  if Jb = nil then
    Exit;
  pRec.Add(C_B_SCHEMA, pSb.Schema(R, 'b'));
  var Meta: TJSONValue:= Jb.FindValue('metadata');
  pRec.Add(C_B_PROF, C4Rx(Joined(PV(Meta, 'sbom:profile')), 'BSI TR-03183-2'));
  pRec.Add(C_B_CREATOR, (Cnt(Meta, 'authors') = 1) and (JS(Meta, 'authors[0].name') = 'Test Maker') and
    (JS(Meta, 'authors[0].email') = 'sbom@example.org'));
  var App: TJSONValue:= Jb.FindValue('metadata.component');
  var Sha: string:= THashSHA2.GetHashStringFromFile(pSb.Pe, SHA512).ToLower;
  pRec.Add(C_B_APP, (JS(App, 'hashes[0].content') = Sha) and (JS(App, 'version') = '1.2.3') and  // dl:ok boolean-expression-complexity@d9cd -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    SameText(FileProp(App, 'bsi:component:filename'), 'SbomApp.exe') and SameText(FileProp(App, 'bsi:component:executable'), 'executable') and
    SameText(FileProp(App, 'bsi:component:archive'), 'no archive') and SameText(FileProp(App, 'bsi:component:structured'), 'unstructured'));
  pRec.Add(C_B_LIC, Absent(App, 'licenses') and HasRx(PV(App, 'bsi:unfilled'), '^licence: '));
  var Rtl: TJSONValue:= Comp(Jb, REF_RTL);
  pRec.Add(C_B_RTL, JS(Rtl, 'supplier.name').ToLower.StartsWith('embarcadero') and (JS(Rtl, 'version') = '37.0') and
    (not Absent(Rtl, 'licenses')) and (not HasRx(PV(Rtl, 'bsi:unfilled'), '^(supplier|version|licence): ')));
  pRec.Add(C_B_RTLF, HasRx(PV(Rtl, 'bsi:unfilled'), '^filename: .*linked') and HasRx(PV(Rtl, 'bsi:unfilled'), '^hash: ') and
    Absent(Rtl, 'hashes'));
  var Acme: TJSONValue:= Comp(Jb, REF_ACME);
  pRec.Add(C_B_ACME, Absent(Acme, 'supplier') and Absent(Acme, 'version') and Absent(Acme, 'licenses') and  // dl:ok boolean-expression-complexity@6dc1 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    HasRx(PV(Acme, 'bsi:unfilled'), '^supplier: ') and HasRx(PV(Acme, 'bsi:unfilled'), '^version: ') and
    HasRx(PV(Acme, 'bsi:unfilled'), '^licence: '), Joined(PV(Acme, 'bsi:unfilled')));
  var Count: Integer:= StrToIntDef(Pv1(Meta, 'sbom:bsiUnfilledCount'), 0);
  var Actual: Integer:= UnfilledSum(Jb);
  pRec.Add(C_B_CNT, (Count > 0) and (Count = Actual), Count.ToString + ' vs ' + Actual.ToString);
  pRec.Add(C_B_ERR, C4Rx(R.StdErr, 'BSI') and C4Rx(R.StdErr, 'unfilled'));
  pRec.Add(C_B_MAP, Has(PV(App, 'linked'), 'yes'));
  // B1 / B2 / B5 / B3 / B4
  R:= pSb.SbomRun(['--bsi']);
  var Jc: TJSONValue:= pSb.Doc(R);
  pRec.Add(C_B1_EXIT, (R.ExitCode = 0) and (Jc <> nil), Detail(R));
  if Jc <> nil then
  begin
    pRec.Add(C_B1_SCHEMA, pSb.Schema(R, 'b1'));
    var App1: TJSONValue:= Jc.FindValue('metadata.component');
    pRec.Add(C_B1_HASH, Absent(App1, 'hashes') and HasRx(PV(App1, 'bsi:unfilled'), '^hash: .*--exe') and
      HasRx(PV(App1, 'bsi:unfilled'), '^filename: '));
    pRec.Add(C_B1_VER, Absent(App1, 'version') and HasRx(PV(App1, 'bsi:unfilled'), '^version: .*--app-version'));
    pRec.Add(C_B2, Absent(Jc, 'metadata.authors') and HasRx(PV(Jc.FindValue('metadata'), 'bsi:unfilled'), '^creator: .*--creator'));
  end;
  R:= pSb.SbomRun(['--bsi', '--exe', pSb.Deliv]);
  var Jt: TJSONValue:= pSb.Doc(R);
  var Ta: TJSONValue:= nil;
  if Jt <> nil then
    Ta:= Jt.FindValue('metadata.component');
  pRec.Add(C_B5, (Jt <> nil) and (R.ExitCode = 0) and SameText(FileProp(Ta, 'bsi:component:filename'), 'SbomApp.exe.txt') and  // dl:ok boolean-expression-complexity@254e -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    (not Absent(Ta, 'hashes')) and (Length(PropRaw(Ta, 'bsi:component:executable')) = 0) and
    HasRx(PV(Ta, 'bsi:unfilled'), '^file-properties: .*MZ'));
  R:= pSb.SbomRun([]);
  var Jp: TJSONValue:= pSb.Doc(R);
  pRec.Add(C_B3, (Jp <> nil) and (not C4Rx(R.StdOut, 'bsi:')) and (JS(Comp(Jp, REF_ACME), 'supplier.name') = 'unknown supplier'));
  R:= pSb.SbomRun(['--creator']);
  pRec.Add(C_B4_CR, (R.ExitCode = 2) and C4Rx(R.StdErr, '--creator'), Detail(R));
  R:= pSb.SbomRun(['--bsi', '--creator-email', 'not-an-address']);
  pRec.Add(C_B4_EM, (R.ExitCode = 2) and C4Rx(R.StdErr, 'creator-email') and (R.StdOut.Trim = ''), Detail(R));
end;

function PurlsLowercase: Boolean;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\sbom-libraries.json')));
  var Total: Integer:= 0;
  var Bad: Integer:= 0;
  try
    if Root is TJSONObject then
      for var P: TJSONPair in TJSONObject(Root) do
      begin
        var Items: TArray<TJSONValue>:= nil;
        if P.JsonValue is TJSONArray then
          for var E: TJSONValue in TJSONArray(P.JsonValue) do
            Items:= Items + [E]
        else
          Items:= [P.JsonValue];
        for var It: TJSONValue in Items do
        begin
          var Purl: string:= JS(It, 'purl');
          if Purl = '' then
            Continue;
          Inc(Total);
          if (Purl.StartsWith('pkg:github/') or Purl.StartsWith('pkg:bitbucket/')) and (Purl <> Purl.ToLowerInvariant) then
            Inc(Bad);
        end;
      end;
  finally
    Root.Free;
  end;
  Result:= (Total > 0) and (Bad = 0);
end;

procedure TDLT4e10V156Sbom2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10sbom2');
  var Sb: TSb:= TSb.Create;
  var Mine: TArray<string>:= Ids;
  try
    try
      var Fix: string:= TDLPaths.Repo('tests\fixtures\sbom');
      Sb.Work:= Fx.Work;
      Sb.ProjDb:= Fx.P('proj.sqlite');
      Sb.LibDb:= Fx.P('lib.sqlite');
      Sb.Dproj:= TPath.Combine(Fix, 'proj\app\SbomApp.dproj');
      Sb.Deliv:= TPath.Combine(Fix, 'delivered\SbomApp.exe.txt');
      Sb.Map:= TPath.Combine(Fix, 'map\SbomApp.map');
      Sb.Pe:= Fx.P('SbomApp.exe');
      Sb.Bundle:= Fx.P('bom-1.6.bundled.schema.json');
      TFile.WriteAllBytes(Sb.Pe, TBytes.Create(MZ_HEADER[0], MZ_HEADER[1], MZ_HEADER[2], MZ_HEADER[3], MZ_HEADER[4], MZ_HEADER[5],
        MZ_HEADER[6], MZ_HEADER[7]));
      if not MakeBundle(TPath.Combine(Fix, 'schema'), Sb.Bundle) then
        raise ET4e10.Create('pwsh 7 Test-Json is not available (schema bundle not built)');
      var R: TDLProcResult:= Sb.Run(['index', TPath.Combine(Fix, 'proj'), '--db', Sb.ProjDb]);
      FRec.Add(C_SETUP_P, R.ExitCode = 0, 'exit ' + R.ExitCode.ToString);
      R:= Sb.Run(['index', TPath.Combine(Fix, 'libs'), '--db', Sb.LibDb]);
      FRec.Add(C_SETUP_L, R.ExitCode = 0, 'exit ' + R.ExitCode.ToString);
      var MapText: string:= TFile.ReadAllText(Sb.Map);
      FRec.Add(C_MAPFIX, C4Rx(MapText, 'Detailed map of segments') and C4Rx(MapText, 'M=AppMain ') and C4Rx(MapText, 'M=SharedUnit ') and
        C4Rx(MapText, 'M=SbomApp '));
      var Lines: TArray<string>:= TFile.ReadAllLines(Sb.Map);
      SetupMapChecks(FRec, Sb, Lines);
      RefusalChecks(FRec, Sb, Lines);
      BsiChecks(FRec, Sb);
      FRec.Add(C_B6, PurlsLowercase);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Sb.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e10V156Sbom2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V156Sbom2Test.TT4e10Sbom2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10Sbom2Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V156Sbom2Test);

end.
