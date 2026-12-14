unit DLT.V169Orm168.GenLint;

/// <summary>1.69 lane ORM168: the code the ORM generator emits is lint-clean. OrmGenTests.exe --emit-fixture generates the
/// i/u units of the fieldrepo fixtures, the engine indexes them with the stub units and lint-all runs with the new-code rule
/// set; each fixed class of finding must be 0 on the generated units, and the same run on LintBad.pas must fire (positive
/// control: a filter that matches nothing would pass vacuously).</summary>
/// <remarks>Accepted without a finding: component-palette-icon (a deployment asset of the registering package) and the info-level
/// rtti-unavailable note 'covered by hand' (regions 16 / 17), the same two reasons as run_fieldrepo_ormgen_run.ps1. The engine is SPAWNED (TDLPaths.EngineExe); every scratch file lives in one temp folder that TearDownFixture
/// deletes. The library DB is only read. OrmGenTests.exe must be built (build\_build_fieldrepo_ormgen_tests_local.bat); the
/// fixture builds it when it is missing. lint --json is a bare ARRAY with file_path / rule / start_line. Category v169orm168.</remarks>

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
    FGen, FBad: TArray<string>;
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
    /// <summary>Every enabled rule is 0 (any rule, not only the named classes), bar the reasoned asset rule.</summary>
    [Test] procedure NoFindingOfAnyRule;
    /// <summary>The same run reports each named rule on LintBad.pas, so a 0 above is a real 0.</summary>
    /// <param name="pRule">Lint rule id.</param>
    [Test]
    [TestCase('multiple', 'with-statement')]
    [TestCase('magic', 'magic-literal')]
    [TestCase('isnot', 'is-not-operator')]
    procedure ControlFiresOnLintBad(const pRule: string);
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
    'unused-unit-in-uses,doc-placeholder,is-not-operator,unused-local,property-accessor-name,raise-bare-exception';
  GEN_FILE_RX = '\\([iu](ORMFIX|PLAINFIX|EMPTYFIX)(_SERVER|_CLIENT)?|uMic(Server|Client)DataService)\.pas$';
  LINTBAD_RX = '\\LintBad\.pas$';  // dl:ok hardcoded-absolute-path@d086 -- REVIEWED 2026-12-12 v169 ORM168: a regular expression over lint file_path values, not a filesystem path
  REASONED_RULE = 'component-palette-icon';
  MS_PER_MIN = 60000;
  LIBRARY_FALLBACK = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@9f43 -- REVIEWED 2026-12-13 INT-ROLL2: the platform library DB lives at this fixed machine path (resolve-dbs names the same file); read only
  LINT_TIMEOUT_MS = 10 * MS_PER_MIN;
  MSG_LEN = 300;
  FIELD_COUNT = 5;
  IX_SEVERITY = 3;
  IX_MESSAGE = 4;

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
function LintFolder(const pDir, pLib: string): TArray<string>;
begin
  var Ix: TDLProcResult:= RunEngine(['index', '--project', TPath.Combine(pDir, 'OrmGenAssignRun.dpr'), '--db', TPath.Combine(pDir, 'lint.sqlite'),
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

{ the two findings the runner accepts: a deployment asset of the registering package, and the info note on a hand-streamed record }
function Reasoned(const pRow: TArray<string>): Boolean;
begin
  Result:= (pRow[1] = REASONED_RULE) or ((pRow[1] = 'rtti-unavailable') and (pRow[IX_SEVERITY] = 'info') and
    pRow[IX_MESSAGE].Contains('covered by hand'));
end;

function Matching(const pRows: TArray<string>; const pFileRx, pRule: string): TArray<string>;
begin
  Result:= nil;
  for var Row: string in pRows do
  begin
    var P: TArray<string>:= Row.Split(['|'], FIELD_COUNT);
    if (Length(P) = FIELD_COUNT) and TRegEx.IsMatch(P[0], pFileRx, [roIgnoreCase]) and ((pRule = '') or (P[1] = pRule)) and not Reasoned(P) then
      Result:= Result + [Row];
  end;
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
    var Dpr: string:= TPath.Combine(Lb, 'OrmGenAssignRun.dpr');
    TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('  uFixtureRegistry;', '  uFixtureRegistry,'#13#10'  LintBad;'), TEncoding.ASCII);
    FBad:= LintFolder(Lb, Lib);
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

initialization
  TDUnitX.RegisterTestFixture(TDLV169Orm168GenLint);

end.
