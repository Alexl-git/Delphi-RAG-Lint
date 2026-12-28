unit DLT.V169Orm168.GenLint;

/// <summary>1.69 lane ORM168: the code the ORM generator emits is lint-clean. OrmGenTests.exe --emit-fixture generates the
/// i/u units of the fieldrepo fixtures, the engine indexes them with the stub units and lint-all runs with the new-code rule
/// set; each fixed class of finding must be 0 on the generated units, and the same run on LintBad.pas must fire (positive
/// control: a filter that matches nothing would pass vacuously).</summary>
/// <remarks>Nothing is accepted without a finding (v170 ORMGENLINT): component-palette-icon (a deployment asset of the registering
/// package) and the info-level rtti-unavailable note on a record column regions 16 / 17 stream are reviewed IN the generated line by a
/// generator dl:ok marker the checker verifies (review-marker-stale / -unused enabled); GeneratorMarkersAreNotVacuous strips them
/// in the control folder and sees both rules fire, as run_fieldrepo_ormgen_run.ps1 does. The engine is SPAWNED (TDLPaths.EngineExe); every scratch file lives in one temp folder that TearDownFixture
/// deletes. The library DB is only read. OrmGenTests.exe must be built (build\_build_fieldrepo_ormgen_tests_local.bat); the
/// fixture builds it when it is missing. lint --json is a bare ARRAY with file_path / rule / start_line. Category v169orm168.
/// v169 ORM-TAIL (rows ORM3S-6, L-ORMGEN6): every owner ruling of INBOX-orm3-server-153 (2026-11-23) the generator owns is
/// evidenced one by one -- a zero per rule AND a control per rule that fires on LintBad.pas in the same run; ruling 1
/// (param-name-prefix spares Value / Source / Owner) and ruling 6 (AssignTo copies through a typed local, no `with`) get
/// their own checks. OrmGenAssignRun.dpr never lists the DI and data-service units, so a second project (DiRun.dpr, a
/// SERVER-like program that calls RegisterDependenciesServer / RegisterDependenciesClient at start-up) lints them; a third
/// (the same program without the calls) is the control of di-registration-unreachable.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the generate / lint step cannot run.</summary>
  EOrmGenLintSetup = class(Exception);

  /// <summary>Generate + lint of the ORM generator output.</summary>
  [TestFixture]
  [Category('v169orm168')]
  TDLV169Orm168GenLint = class
  strict private
    FWork: string;
    FGen, FBad, FDi, FDiNoCall: TArray<string>;
    FSetupError: string;
  public
    /// <summary>Generates the fixtures, indexes and lints them (and LintBad.pas for the control).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The lint ran and saw the generated units (positive control of the filter).</summary>
    [Test] procedure LintSawGeneratedUnits;
    /// <summary>One rule is 0 on the generated units.</summary>
    /// <param name="pRule">Lint rule id.</param>
    [Test]
    [TestCase('multiple-statements-per-line', 'multiple-statements-per-line')]
    [TestCase('magic-literal', 'magic-literal')]
    [TestCase('commented-out-code', 'commented-out-code')]
    [TestCase('with-statement', 'with-statement')]
    [TestCase('with-hides-outer-symbol', 'with-hides-outer-symbol')]
    [TestCase('unused-unit-in-uses', 'unused-unit-in-uses')]
    [TestCase('doc-placeholder', 'doc-placeholder')]
    [TestCase('is-not-operator', 'is-not-operator')]
    [TestCase('unused-local', 'unused-local')]
    [TestCase('property-accessor-name', 'property-accessor-name')]
    [TestCase('raise-bare-exception', 'raise-bare-exception')]
    procedure RuleIsZeroOnGeneratedUnits(const pRule: string);
    /// <summary>Every enabled rule is 0 (any rule, not only the named classes), the generator's review markers included.</summary>
    [Test] procedure NoFindingOfAnyRule;
    /// <summary>The same run reports each named rule on LintBad.pas, so a 0 above is a real 0 (one control per rule of
    /// RuleIsZeroOnGeneratedUnits, v169 ORM-TAIL).</summary>
    /// <param name="pRule">Lint rule id.</param>
    [Test]
    [TestCase('multiple-statements-per-line', 'multiple-statements-per-line')]
    [TestCase('magic-literal', 'magic-literal')]
    [TestCase('commented-out-code', 'commented-out-code')]
    [TestCase('with-statement', 'with-statement')]
    [TestCase('with-hides-outer-symbol', 'with-hides-outer-symbol')]
    [TestCase('unused-unit-in-uses', 'unused-unit-in-uses')]
    [TestCase('doc-placeholder', 'doc-placeholder')]
    [TestCase('is-not-operator', 'is-not-operator')]
    [TestCase('unused-local', 'unused-local')]
    [TestCase('property-accessor-name', 'property-accessor-name')]
    [TestCase('raise-bare-exception', 'raise-bare-exception')]
    [TestCase('param-name-prefix', 'param-name-prefix')]
    procedure ControlFiresOnLintBad(const pRule: string);
    /// <summary>Owner ruling 1: param-name-prefix reports LintBad's `Obj` but none of the exempt names `Value`, `Source`
    /// and `Owner` LintBad also declares.</summary>
    [Test] procedure ParamNamePrefixSparesValueSourceOwner;
    /// <summary>Owner ruling 6: every generated AssignTo copies through `var LDest: Tmc<T>:= Tmc<T>(pDest);` and no generated
    /// unit holds a `with` statement.</summary>
    [Test] procedure AssignToCopiesThroughTypedLocal;
    /// <summary>v170 ORMGENLINT control: with the generator markers stripped, rtti-unavailable stays silent on uORMFIX (v240:
    /// DefineProperties streams BCD and STAMP, no info note) and (v170 REGSPLIT) component-palette-icon on uMicOrmRegister only -- once per class, all on its one
    /// RegisterComponents line -- so the zero in NoFindingOfAnyRule is the markers' doing.</summary>
    [Test] procedure GeneratorMarkersAreNotVacuous;
    /// <summary>The DI project indexed the unit (positive control of the DI lint: a unit outside the closure has no
    /// finding and would pass vacuously).</summary>
    /// <param name="pUnit">Unit name as the program's uses clause names it.</param>
    [Test]
    [TestCase('uDIContainerConfig', 'uDIContainerConfig')]
    [TestCase('uDIContainerConfig_Client', 'uDIContainerConfig_Client')]
    [TestCase('uMicServerDataService', 'uMicServerDataService')]
    [TestCase('uMicClientDataService', 'uMicClientDataService')]
    [TestCase('uMicStreamFields', 'uMicStreamFields')]
    procedure DiProjectIndexedUnit(const pUnit: string);
    /// <summary>The DI units, the data-service bases and uMicStreamFields have no finding of any rule (owner ruling 4
    /// included: the client DI unit lists no unused unit).</summary>
    [Test] procedure DiUnitsHaveNoFinding;
    /// <summary>L-ORMGEN6: a program that calls RegisterDependenciesServer at start-up (as the ORM3 SERVER does) gets no
    /// di-registration-unreachable for the generated registrations.</summary>
    [Test] procedure RegistrationReachedFromStartUp;
    /// <summary>Control of RegistrationReachedFromStartUp: without the call the rule fires on the DI unit, its root
    /// RegisterDependenciesServer included (one or more findings: a chain may be reported root-only).</summary>
    [Test] procedure RegistrationUnreachableWithoutCall;
    /// <summary>Owner 2026-12-15 (Q1b): the per-table registrations are generic, so the DI rules see them -- resolving
    /// a registered data service and data object (ORMFIX) is not di-resolve-unregistered ...</summary>
    [Test] procedure RegisteredDataServiceResolveIsClean;
    /// <summary>... and resolving the data service of a table the DI unit does not register (EMPTYFIX) is.</summary>
    [Test] procedure UnregisteredDataServiceResolveFires;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  ENABLE_RULES = 'multiple-statements-per-line,magic-literal,commented-out-code,with-hides-outer-symbol,with-statement,' +
    'unused-unit-in-uses,doc-placeholder,is-not-operator,unused-local,property-accessor-name,raise-bare-exception,' +
    'review-marker-stale,review-marker-unused';
  GEN_FILE_RX = '\\([iu](ORMFIX|PLAINFIX|EMPTYFIX)(_SERVER|_CLIENT)?|uMic(Server|Client)DataService|uMicOrmRegister)\.pas$';
  LINTBAD_RX = '\\LintBad\.pas$';  // dl:ok hardcoded-absolute-path@d086 -- REVIEWED 2026-12-12 v169 ORM168: a regular expression over lint file_path values, not a filesystem path
  UORMFIX_RX = '(^|[^\w])uORMFIX\.pas$';
  { v170 REGSPLIT: the one design-time unit with Register (the u units register nothing) }
  REGISTER_UNIT = 'uMicOrmRegister.PAS';
  UREGISTER_RX = '(^|[^\w])uMicOrmRegister\.pas$';
  FIXTURE_CLASSES = 3;
  GEN_MARKER_RX = '[ \t]*// dl:ok (component-palette-icon|rtti-unavailable)@[^\r\n]*';
  RULE_PALETTE_ICON = 'component-palette-icon';
  RULE_RTTI = 'rtti-unavailable';
  { v240 ORMGEN24 (owner Q1): rtti-unavailable is silent under DefineProperties -- no note and no marker on the record columns }
  RTTI_NOTES = 0;
  MS_PER_MIN = 60000;
  LIBRARY_FALLBACK = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@9f43 -- REVIEWED 2026-12-13 INT-ROLL2: the platform library DB lives at this fixed machine path (resolve-dbs names the same file); read only
  LINT_TIMEOUT_MS = 10 * MS_PER_MIN;
  MSG_LEN = 300;
  FIELD_COUNT = 5;
  IX_SEVERITY = 3;
  IX_LINE = 2;
  ASSIGN_DPR = 'OrmGenAssignRun.dpr';
  DI_DPR = 'DiRun.dpr';
  DI_FILE_RX = '\\(uDIContainerConfig(_Client)?|uMic(Server|Client)DataService|uMicStreamFields)\.pas$';
  DI_SERVER_RX = '\\(uDIContainerConfig)\.pas$';
  ANY_FILE_RX = '.';
  RULE_UNREACHABLE = 'di-registration-unreachable';
  RULE_PARAM_PREFIX = 'param-name-prefix';
  RULE_UNREGISTERED = 'di-resolve-unregistered';
  ROOT_ROUTINE = 'RegisterDependenciesServer';
  { a SERVER-like program: the registrations run at start-up; the client data services are named so their units are
    used; it resolves a registered table (ORMFIX: service + object) and one the DI unit does not register (EMPTYFIX) }
  DI_PROGRAM_HEAD = 'program DiRun;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10'  Spring.Container,'#13#10 +
    '  IuMicObject,'#13#10'  iORMFIX,'#13#10'  iEMPTYFIX,'#13#10'  uORMFIX_CLIENT,'#13#10 +
    '  uPLAINFIX_CLIENT,'#13#10'  uDIContainerConfig,'#13#10'  uDIContainerConfig_Client in ''uDIContainerConfig_Client.PAS'';' +
    #13#10#13#10'var'#13#10'  GService: IDataService<ImcORMFIX>;'#13#10'  GObject: ImcORMFIX;'#13#10 +
    '  GMissing: IDataService<ImcEMPTYFIX>;'#13#10#13#10'begin'#13#10;
  DI_PROGRAM_CALLS = '  RegisterDependenciesServer;'#13#10'  RegisterDependenciesClient;'#13#10;
  { each Resolve is the right side of an assignment: di-resolve-unregistered (1.69 engine) does not see a Resolve
    used inside an expression such as `Resolve<I> <> nil` }
  DI_PROGRAM_TAIL = '  Writeln(TDataService_ORMFIX_CLIENT.ClassName, TDataService_PLAINFIX_CLIENT.ClassName);'#13#10 +
    '  GService:= GlobalContainer.Resolve<IDataService<ImcORMFIX>>;'#13#10'  GObject:= GlobalContainer.Resolve<ImcORMFIX>;'#13#10 +
    '  GMissing:= GlobalContainer.Resolve<IDataService<ImcEMPTYFIX>>;'#13#10 +
    '  Writeln(Assigned(GService), Assigned(GObject), Assigned(GMissing));'#13#10'end.'#13#10;
  WITH_STATEMENT_RX = '(?im)^\s*with\s';
  ASSIGNTO_LOCAL_RX = 'var LDest: Tmc\w+:= Tmc\w+\(pDest\);';
  COLUMN_COPY = ':= Self.f';

function RunEngine(const pArgs: array of string; const pOutFile: string = ''): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', LINT_TIMEOUT_MS);
  if pOutFile <> '' then
    TFile.WriteAllText(pOutFile, Result.StdOut, TEncoding.ASCII);
end;

{ the library DB resolve-dbs names for Win64 (read only) }
function LibraryDb: string;
begin
  Result:= '';
  for var Line: string in RunEngine(['resolve-dbs', '--platform', 'Win64']).StdOut.Split([#10]) do
    if Line.Trim.ToLower.Contains('library-win64') and Line.Trim.ToLower.EndsWith('.sqlite') then
      Exit(Line.Trim);
  { a private engine copy with its own drag-lint.json lists no DB: the platform library lives at its fixed path }
  if TFile.Exists(LIBRARY_FALLBACK) then
    Result:= LIBRARY_FALLBACK;
end;

procedure CopyAll(const pFrom, pMask, pTo: string; const pSkip: string);
begin
  for var F: string in TDirectory.GetFiles(pFrom, pMask) do
    if not SameText(TPath.GetFileName(F), pSkip) then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
end;

{ index + lint-all of one folder; the result is the lint JSON array rendered as "file|rule|line" rows }
function LintFolder(const pDir, pLib: string; const pDpr: string = ASSIGN_DPR): TArray<string>;
begin
  var Ix: TDLProcResult:= RunEngine(['index', '--project', TPath.Combine(pDir, pDpr), '--db', TPath.Combine(pDir, 'lint.sqlite'),
    '--library-db', pLib]);
  if not TFile.Exists(TPath.Combine(pDir, 'lint.sqlite')) then
    raise EOrmGenLintSetup.Create('index made no db (exit ' + IntToStr(Ix.ExitCode) + '): ' + Copy(Ix.Both, 1, MSG_LEN));
  var R: TDLProcResult:= RunEngine(['lint-all', '--db', TPath.Combine(pDir, 'lint.sqlite'), '--library-db', pLib,
    '--enable', ENABLE_RULES, '--json']);
  var Arr: TJSONArray:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONArray;
  if Arr = nil then
    raise EOrmGenLintSetup.Create('lint --json is not an array: ' + Copy(R.Both, 1, MSG_LEN));
  try
    SetLength(Result, Arr.Count);
    for var I: Integer:= 0 to Arr.Count - 1 do
    begin
      var O: TJSONObject:= Arr.Items[I] as TJSONObject;
      Result[I]:= O.GetValue<string>('file_path') + '|' + O.GetValue<string>('rule') + '|' + O.GetValue<string>('start_line') + '|' +
        O.GetValue<string>('severity') + '|' + O.GetValue<string>('message');
    end;
  finally
    Arr.Free;
  end;
end;

function Matching(const pRows: TArray<string>; const pFileRx, pRule: string): TArray<string>;
begin
  Result:= nil;
  for var Row: string in pRows do
  begin
    var P: TArray<string>:= Row.Split(['|'], FIELD_COUNT);
    if (Length(P) = FIELD_COUNT) and TRegEx.IsMatch(P[0], pFileRx, [roIgnoreCase]) and ((pRule = '') or (P[1] = pRule)) then
      Result:= Result + [Row];
  end;
end;

{ a DI project folder: the stubs (without LintBad.pas), the generated units and DiRun.dpr, with or without the calls }
function LintDiFolder(const pDir, pStubs, pGenDir, pLib: string; pCalls: Boolean): TArray<string>;
begin
  TDirectory.CreateDirectory(pDir);
  CopyAll(pStubs, '*.pas', pDir, 'LintBad.pas');
  CopyAll(pGenDir, '*.pas', pDir, '');
  TFile.WriteAllText(TPath.Combine(pDir, DI_DPR), DI_PROGRAM_HEAD + (if pCalls then DI_PROGRAM_CALLS else '') + DI_PROGRAM_TAIL,
    TEncoding.ASCII);
  Result:= LintFolder(pDir, pLib, DI_DPR);
end;

procedure TDLV169Orm168GenLint.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169orm168');
  try
    var Exe: string:= TDLPaths.Repo('tests\fieldrepo\OrmGenTests.exe');
    if not TFile.Exists(Exe) then
      TDLProcess.Run('cmd.exe', ['/c', TDLPaths.Repo('build\_build_fieldrepo_ormgen_tests_local.bat')], '', LINT_TIMEOUT_MS);
    var Fx: string:= TPath.Combine(FWork, 'fx');
    TDirectory.CreateDirectory(FWork);
    var Gen: TDLProcResult:= TDLProcess.Run(Exe, ['--emit-fixture', Fx], FWork, LINT_TIMEOUT_MS);
    if Gen.ExitCode <> 0 then
      raise EOrmGenLintSetup.Create('--emit-fixture failed: ' + Copy(Gen.Both, 1, MSG_LEN));
    var Stubs: string:= TDLPaths.Repo('tests\fieldrepo\ormgen');
    var Lib: string:= LibraryDb;
    var Ld: string:= TPath.Combine(FWork, 'new');
    TDirectory.CreateDirectory(Ld);
    CopyAll(Stubs, '*.*', Ld, 'LintBad.pas');
    CopyAll(TPath.Combine(Fx, 'new'), '*.pas', Ld, '');
    FGen:= LintFolder(Ld, Lib);
    var Lb: string:= TPath.Combine(FWork, 'bad');
    TDirectory.CreateDirectory(Lb);
    CopyAll(Ld, '*.pas', Lb, '');
    CopyAll(Ld, '*.dpr', Lb, '');
    TFile.Copy(TPath.Combine(Stubs, 'LintBad.pas'), TPath.Combine(Lb, 'LintBad.pas'), True);
    { v170 ORMGENLINT / REGSPLIT: the control folder's uORMFIX and uMicOrmRegister lose their generator markers (GeneratorMarkersAreNotVacuous) }
    for var Mf: string in ['uORMFIX.PAS', REGISTER_UNIT] do
    begin
      var Ufx: string:= TPath.Combine(Lb, Mf);
      TFile.WriteAllText(Ufx, TRegEx.Replace(TFile.ReadAllText(Ufx), GEN_MARKER_RX, ''), TEncoding.ASCII);
    end;
    var Dpr: string:= TPath.Combine(Lb, 'OrmGenAssignRun.dpr');
    TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('  uFixtureRegistry,', '  uFixtureRegistry,'#13#10'  LintBad,'), TEncoding.ASCII);
    FBad:= LintFolder(Lb, Lib);
    FDi:= LintDiFolder(TPath.Combine(FWork, 'di'), Stubs, TPath.Combine(Fx, 'new'), Lib, True);
    FDiNoCall:= LintDiFolder(TPath.Combine(FWork, 'dinocall'), Stubs, TPath.Combine(Fx, 'new'), Lib, False);
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-12 v169 ORM168: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV169Orm168GenLint.TearDownFixture;
begin
  if (FWork <> '') and TDirectory.Exists(FWork) then
    TDirectory.Delete(FWork, True);
end;

procedure TDLV169Orm168GenLint.LintSawGeneratedUnits;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(FGen) > 0, 'lint-all returned no finding at all over the project (stubs alone have some)');
end;

procedure TDLV169Orm168GenLint.RuleIsZeroOnGeneratedUnits(const pRule: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(Matching(FGen, GEN_FILE_RX, pRule)) = 0, pRule + ': ' + string.Join(' ; ', Matching(FGen, GEN_FILE_RX, pRule)));
end;

procedure TDLV169Orm168GenLint.NoFindingOfAnyRule;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(Matching(FGen, GEN_FILE_RX, '')) = 0, string.Join(' ; ', Matching(FGen, GEN_FILE_RX, '')));
end;

procedure TDLV169Orm168GenLint.ControlFiresOnLintBad(const pRule: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(Matching(FBad, LINTBAD_RX, pRule)) > 0, pRule + ' did not fire on LintBad.pas: the filter is blind');
end;

procedure TDLV169Orm168GenLint.GeneratorMarkersAreNotVacuous;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Rtti: Integer:= 0;
  for var Row: string in Matching(FBad, UORMFIX_RX, RULE_RTTI) do
    if Row.Split(['|'], FIELD_COUNT)[IX_SEVERITY] = 'info' then
      Inc(Rtti);
  { v170 REGSPLIT: the palette finding is the registration unit's -- one per class, all on the one reviewed line -- and none is uORMFIX's }
  Assert.AreEqual(0, Integer(Length(Matching(FBad, UORMFIX_RX, RULE_PALETTE_ICON))), 'component-palette-icon on the stripped uORMFIX');
  var Palette: TArray<string>:= Matching(FBad, UREGISTER_RX, RULE_PALETTE_ICON);
  Assert.AreEqual(FIXTURE_CLASSES, Integer(Length(Palette)), 'component-palette-icon on the stripped uMicOrmRegister');
  for var Row: string in Palette do
    Assert.AreEqual(Palette[0].Split(['|'], FIELD_COUNT)[IX_LINE], Row.Split(['|'], FIELD_COUNT)[IX_LINE], 'the classes share the one reviewed line');
  Assert.AreEqual(RTTI_NOTES, Rtti, 'info-level rtti-unavailable on the stripped uORMFIX');
end;

procedure TDLV169Orm168GenLint.ParamNamePrefixSparesValueSourceOwner;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Rows: TArray<string>:= Matching(FBad, LINTBAD_RX, RULE_PARAM_PREFIX);
  var Joined: string:= string.Join(' ; ', Rows);
  Assert.IsTrue(Joined.Contains('"Obj"'), 'the control name Obj is not reported: ' + Joined);
  for var Exempt: string in ['"Value"', '"Source"', '"Owner"'] do
    Assert.IsFalse(Joined.Contains(Exempt), Exempt + ' is reported although ruling 1 exempts it: ' + Joined);
end;

procedure TDLV169Orm168GenLint.AssignToCopiesThroughTypedLocal;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Checked: Integer:= 0;
  for var F: string in TDirectory.GetFiles(TPath.Combine(FWork, 'fx\new'), '*.pas') do
  begin
    var Text: string:= TFile.ReadAllText(F);
    Assert.IsFalse(TRegEx.IsMatch(Text, WITH_STATEMENT_RX), TPath.GetFileName(F) + ' holds a with statement');
    { a table without columns (EMPTYFIX) has an empty copy region: nothing to copy, no local }
    if Text.Contains('.AssignTo(pDest: TPersistent);') and Text.Contains(COLUMN_COPY) then
    begin
      Assert.IsTrue(TRegEx.IsMatch(Text, ASSIGNTO_LOCAL_RX), TPath.GetFileName(F) + ': AssignTo does not copy through LDest');
      Inc(Checked);
    end;
  end;
  Assert.IsTrue(Checked > 0, 'no generated AssignTo found: the check saw nothing');
end;

procedure TDLV169Orm168GenLint.DiProjectIndexedUnit(const pUnit: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var R: TDLProcResult:= RunEngine(['query', '--name', pUnit, '--db', TPath.Combine(FWork, 'di\lint.sqlite'), '--exact']);
  Assert.IsTrue(TRegEx.IsMatch(R.StdOut, '(?im)^unit\s+' + pUnit + '\s'), pUnit + ' is not in the DI project index: ' +
    Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV169Orm168GenLint.DiUnitsHaveNoFinding;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(Matching(FDi, DI_FILE_RX, '')) = 0, string.Join(' ; ', Matching(FDi, DI_FILE_RX, '')));
end;

procedure TDLV169Orm168GenLint.RegistrationReachedFromStartUp;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(Matching(FDi, ANY_FILE_RX, RULE_UNREACHABLE)) = 0,
    string.Join(' ; ', Matching(FDi, ANY_FILE_RX, RULE_UNREACHABLE)));
end;

procedure TDLV169Orm168GenLint.RegistrationUnreachableWithoutCall;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Joined: string:= string.Join(' ; ', Matching(FDiNoCall, DI_SERVER_RX, RULE_UNREACHABLE));
  Assert.IsTrue(Joined.Contains(ROOT_ROUTINE), RULE_UNREACHABLE + ' did not fire on the root ' + ROOT_ROUTINE +
    ' of the uncalled DI unit: the zero above would be vacuous; got: ' + Joined);
end;

{ the di-resolve-unregistered rows of the DI project that name the interface (the resolves sit in DiRun.dpr) }
function UnregisteredRows(const pRows: TArray<string>; const pIntf: string): TArray<string>;
begin
  Result:= nil;
  for var Row: string in Matching(pRows, ANY_FILE_RX, RULE_UNREGISTERED) do
    if Row.Contains(pIntf) then
      Result:= Result + [Row];
end;

procedure TDLV169Orm168GenLint.RegisteredDataServiceResolveIsClean;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(UnregisteredRows(FDi, 'ImcORMFIX')) = 0, string.Join(' ; ', UnregisteredRows(FDi, 'ImcORMFIX')));
end;

procedure TDLV169Orm168GenLint.UnregisteredDataServiceResolveFires;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(UnregisteredRows(FDi, 'ImcEMPTYFIX')) > 0, RULE_UNREGISTERED +
    ' is silent on Resolve<IDataService<ImcEMPTYFIX>>: the DI rules do not see the generated registrations; all: ' +
    string.Join(' ; ', Matching(FDi, ANY_FILE_RX, RULE_UNREGISTERED)));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169Orm168GenLint);

end.
