unit DLT.V171genrows.GenDocs;

/// <summary>1.71 lane GENROWS: every public declaration the ORM generator writes carries a real summary, so a generated
/// unit has no missing-doc, doc-placeholder or doc-drift finding (owner ruling 2026-11-23: the generator writes the summaries).
/// OrmGenTests.exe --emit-fixture generates the units, the engine indexes them with the stub units and lint-all runs with
/// the documentation rules.</summary>
/// <remarks>The zero has a control: a second folder holds the same units without their one-line doc tags, and there
/// missing-doc must name the declarations. The engine is spawned (TDLPaths.EngineExe); scratch lives in one temp folder
/// that TearDownFixture deletes; the library DB is only read. OrmGenTests.exe is built when it is missing. Category
/// v171genrows.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the generate / lint step cannot run.</summary>
  EGenDocsSetup = class(Exception);

  /// <summary>Documentation rules over the ORM generator output.</summary>
  [TestFixture]
  [Category('v171genrows')]
  TDLV171genrowsGenDocs = class
  strict private
    FWork: string;
    FGen, FStripped: TArray<string>;
    FSetupError: string;
  public
    /// <summary>Generates the units, lints them, and lints them again without their one-line doc tags.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>No public declaration of a generated unit lacks a doc-comment.</summary>
    [Test] procedure GeneratedUnitsHaveNoMissingDoc;
    /// <summary>No generated doc-comment is template placeholder text.</summary>
    [Test] procedure GeneratedUnitsHaveNoPlaceholder;
    /// <summary>The generated comments name every parameter and result of their declaration.</summary>
    [Test] procedure GeneratedUnitsHaveNoDocDrift;
    /// <summary>Control: without the summaries missing-doc reports the named declaration in the i and the u unit.</summary>
    /// <param name="pName">Declaration name as the finding quotes it.</param>
    [Test]
    [TestCase('Assign', 'Assign')]
    [TestCase('GetClassName', '__GetClassName')]
    procedure StrippedSummariesAreReported(const pName: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  RULE_MISSING = 'missing-doc';
  RULE_PLACEHOLDER = 'doc-placeholder';
  RULE_DRIFT = 'doc-drift';
  GEN_FILE_RX = '\\[iu](ORMFIX|PLAINFIX|EMPTYFIX)(_SERVER|_CLIENT)?\.pas$';
  GEN_MASK = '*FIX*.pas';
  DOC_LINE_RX = '(?m)^[ \t]*/// <(summary|param|returns)\b[^\r\n]*</\1>[ \t]*\r\n';
  ASSIGN_DPR = 'OrmGenAssignRun.dpr';
  DB_NAME = 'lint.sqlite';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-20 v171 GENROWS: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 10 * MS_PER_MIN;
  MSG_LEN = 300;

procedure CopyAll(const pFrom, pMask, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom, pMask) do
    TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
end;

{ index + lint-all of one folder: "file|rule|message" rows of the generated units }
function LintGenerated(const pDir: string): TArray<string>;
begin
  Result:= nil;
  var Db: string:= TPath.Combine(pDir, DB_NAME);
  var Ix: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(pDir, ASSIGN_DPR), '--db', Db,
    '--library-db', LIBRARY_DB], '', STEP_TIMEOUT_MS);
  if not TFile.Exists(Db) then
    raise EGenDocsSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--db', Db, '--library-db', LIBRARY_DB,
    '--enable', RULE_MISSING + ',' + RULE_PLACEHOLDER + ',' + RULE_DRIFT, '--json'], '', STEP_TIMEOUT_MS);
  var Parsed: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if Parsed is not TJSONArray then
      raise EGenDocsSetup.Create('lint --json is not an array: ' + Copy(R.Both, 1, MSG_LEN));
    for var Item: TJSONValue in TJSONArray(Parsed) do
      if TRegEx.IsMatch(Item.GetValue<string>('file_path'), GEN_FILE_RX, [roIgnoreCase]) then
        Result:= Result + [Item.GetValue<string>('file_path') + '|' + Item.GetValue<string>('rule') + '|' +
          Item.GetValue<string>('message')];
  finally
    Parsed.Free;
  end;
end;

function RowsOf(const pRows: TArray<string>; const pPart: string): TArray<string>;
begin
  Result:= nil;
  for var Row: string in pRows do
    if Row.Contains(pPart) then
      Result:= Result + [Row];
end;

procedure TDLV171genrowsGenDocs.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v171genrows');
  try
    var Exe: string:= TDLPaths.Repo('tests\fieldrepo\OrmGenTests.exe');
    if not TFile.Exists(Exe) then
      TDLProcess.Run('cmd.exe', ['/c', TDLPaths.Repo('build\_build_fieldrepo_ormgen_tests_local.bat')], '', STEP_TIMEOUT_MS);
    TDirectory.CreateDirectory(FWork);
    var Fx: string:= TPath.Combine(FWork, 'fx');
    var Emit: TDLProcResult:= TDLProcess.Run(Exe, ['--emit-fixture', Fx], FWork, STEP_TIMEOUT_MS);
    if Emit.ExitCode <> 0 then
      raise EGenDocsSetup.Create('--emit-fixture failed: ' + Copy(Emit.Both, 1, MSG_LEN));
    var Dirs: TArray<string>:= [TPath.Combine(FWork, 'new'), TPath.Combine(FWork, 'stripped')];
    for var Dir: string in Dirs do
    begin
      CopyAll(TDLPaths.Repo('tests\fieldrepo\ormgen'), '*.*', Dir);
      CopyAll(TPath.Combine(Fx, 'new'), '*.pas', Dir);
    end;
    for var F: string in TDirectory.GetFiles(Dirs[1], GEN_MASK) do
      TFile.WriteAllText(F, TRegEx.Replace(TFile.ReadAllText(F), DOC_LINE_RX, ''), TEncoding.ASCII);
    FGen:= LintGenerated(Dirs[0]);
    FStripped:= LintGenerated(Dirs[1]);
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-20 v171 GENROWS: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV171genrowsGenDocs.TearDownFixture;
begin
  if (FWork <> '') and TDirectory.Exists(FWork) then
    TDirectory.Delete(FWork, True);
end;

procedure TDLV171genrowsGenDocs.GeneratedUnitsHaveNoMissingDoc;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', string.Join(' ; ', RowsOf(FGen, '|' + RULE_MISSING + '|')));
end;

procedure TDLV171genrowsGenDocs.GeneratedUnitsHaveNoPlaceholder;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', string.Join(' ; ', RowsOf(FGen, '|' + RULE_PLACEHOLDER + '|')));
end;

procedure TDLV171genrowsGenDocs.GeneratedUnitsHaveNoDocDrift;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', string.Join(' ; ', RowsOf(FGen, '|' + RULE_DRIFT + '|')));
end;

procedure TDLV171genrowsGenDocs.StrippedSummariesAreReported(const pName: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Hits: TArray<string>:= RowsOf(RowsOf(FStripped, '|' + RULE_MISSING + '|'), QuotedStr(pName));
  Assert.IsTrue(Length(RowsOf(Hits, 'uORMFIX')) > 0, 'missing-doc is silent on ' + pName + ' without a summary: the zero is vacuous');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171genrowsGenDocs);

end.