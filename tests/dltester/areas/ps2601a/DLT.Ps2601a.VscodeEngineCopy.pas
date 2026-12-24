unit DLT.Ps2601a.VscodeEngineCopy;

/// <summary>Twin of run_vscode_engine_copy.ps1: the VS Code client must run a PRIVATE COPY of the engine, not the deployed binary the Delphi IDE uses (a running process locks its own image, so an idle VS Code window made the engine deploy fail). tests\vscode\engine-copy-harness.js loads the real extension.js with a stubbed vscode module and drives mirrorEngine / resolveExe over fake engine files in a temp folder; every PASS / FAIL line it prints is one check here.</summary>
/// <remarks>28 harness checks plus the runner's two gates (the harness exit code, at least 10 assertions ran): 30 tests. Without node on PATH the twin SKIPs, as the runner did. The runner also skipped when the extension's node_modules folder was absent; the harness stubs vscode-languageclient and needs no installed module, so the twin always runs it. The runner's -Harness is DLTESTER_VSCODE_COPY_HARNESS: a harness inside a planted tree loads the extension.js of that tree. The harness never opens a real VS Code profile. A harness check that is not listed here turns the exit-code gate red. Category ps2601a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_vscode_engine_copy.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2601a')]
  TDLPs2601aVscodeEngineCopyTest = class
  strict private
    FRec: TS8Rec;
    FNoNode: Boolean;
  public
    /// <summary>Runs the harness once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per check of the harness, plus the runner's two gates.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1VscodeEngineCopyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  METHOD_NAME = 'T1VscodeEngineCopyCheck';
  ENV_HARNESS = 'DLTESTER_VSCODE_COPY_HARNESS';
  ID_RAN = 'at least 10 assertions ran (the harness executed)';
  ID_EXIT = 'engine-copy-harness.js exits 0 and prints only listed checks';
  MIN_ASSERTIONS = 10;
  PASS_MARK = 'PASS ';
  FAIL_MARK = 'FAIL ';

/// <summary>The listed check a harness line belongs to: a FAIL line may carry ": detail" after the name.</summary>
/// <param name="pText">The line without its PASS / FAIL mark.</param>
/// <returns>The check id; empty when no listed check matches.</returns>
function ListedId(const pText: string): string;
begin
  Result:= '';
  for var Id: string in TC4Registry.Ids(METHOD_NAME) do
    if (pText + ': ').StartsWith(Id + ': ') then
      Exit(Id);
end;

procedure TDLPs2601aVscodeEngineCopyTest.SetupFixture;
begin
  FRec:= TS8Rec.Create(METHOD_NAME);
  var Node: string:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
  FNoNode:= Node = '';
  if FNoNode then
    Exit;
  var Harness: string:= GetEnvironmentVariable(ENV_HARNESS);
  if Harness = '' then
    Harness:= TDLPaths.Repo('tests\vscode\engine-copy-harness.js');
  var Work: string:= TDLWorkDir.New('ps2601a-copy');
  try
    var Run: TDLProcResult:= TDLProcess.Run(Node, [Harness], Work);
    var Passed: Integer:= 0;
    var Unlisted: TArray<string>:= [];
    for var Line: string in Run.Both.Replace(#13#10, #10).Split([#10]) do
    begin
      if not (Line.StartsWith(PASS_MARK) or Line.StartsWith(FAIL_MARK)) then
        Continue;
      if Line.StartsWith(PASS_MARK) then
        Inc(Passed);
      var Id: string:= ListedId(Line.Substring(PASS_MARK.Length));
      if Id = '' then
        Unlisted:= Unlisted + [Line]
      else
        FRec.Add(Id, Line.StartsWith(PASS_MARK), Line);
    end;
    FRec.Add(ID_RAN, Passed >= MIN_ASSERTIONS, Format('only %d assertions passed: %s', [Passed, Run.StdErr]));
    FRec.Add(ID_EXIT, (Run.ExitCode = 0) and (Length(Unlisted) = 0), Format('exit=%d unlisted=%s stderr=%s', [Run.ExitCode, string.Join(' | ', Unlisted), Run.StdErr]));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2601aVscodeEngineCopyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2601aVscodeEngineCopyTest.T1VscodeEngineCopyCheck(const pId: string);
begin
  if FNoNode then
    Assert.Pass('SKIP: node is not on PATH (it is not otherwise a dependency of this repo)')
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add(METHOD_NAME, [ID_RAN, ID_EXIT,
    'first mirror reports refreshed', 'the copy exists and is NOT the source path', 'the copied exe has the source content',
    'the DB manifest came along (it is read from beside the exe)', 'the tree-sitter runtimes came along', 'the rules tree came along',
    'the data modules came along (64-bit and modules\x86)', 'the BPL and graph exe were NOT copied', 'an unchanged source is not re-copied',
    'a changed source is copied', 'and the copy now has the new content', 'a rule deleted upstream disappears from the copy',
    'and the surviving rule is still there', 'a module removed upstream disappears from the copy', 'force re-copies even when current',
    'a build directory missing its exe is repaired, not believed', 'two different builds live in DIFFERENT directories',
    'and the new directory has the new content', 'the superseded directory is pruned once nothing holds it',
    'a NEW build publishes even while the previous copy is held', 'and it did NOT land on the held path',
    'and the new copy really has the new content', 'pruning a HELD directory is survived, not thrown',
    'the held directory is pruned on the NEXT activation, after the holder exits', 'a missing engine source yields no exe and says why',
    'resolveExe returns the COPY by default -- this is the whole point', 'engineUpdate=off runs the deployed engine directly',
    'an explicit serverPath overrides everything and makes no copy']);
  TDUnitX.RegisterTestFixture(TDLPs2601aVscodeEngineCopyTest);

end.
