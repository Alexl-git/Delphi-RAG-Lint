unit DLT.T4fs6.V165LspbVscodeHold;

/// <summary>Twin of run_v165_LSPB_vscode_hold.ps1 (LSP-B, 1.65): the extension's enginehold.test.js exists beside the other test\*.test.js files,
/// and every test\*.test.js of the extension passes under node (closeDecision, mayStart, STAND_DOWN_METHOD and the extension.js wiring live in
/// the JS tests; up to 1.64 no battery runner ran enginehold.test.js).</summary>
/// <remarks>Check for check with the runner: the `enginehold.test.js present` Check plus one `&lt;name&gt;.test.js passes` Check per test file
/// (the ids are read from the folder, as the runner's foreach does). Spawns the real node.exe (owner ruling 2026-12-09, twins may spawn
/// real exes); no node_modules are needed. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_LSPB_vscode_hold.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V165LspbVscodeHoldTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V165LspbVscodeHoldCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4fs6.Common;

const
  ID_PRESENT = 'enginehold.test.js present';
  TEST_DIR = 'editors\vscode\drag-lint\test';
  ID_PASSES = ' passes';

procedure TDLT4fs6V165LspbVscodeHoldTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Tests: TArray<string>:= TS6.FilesIn(TEST_DIR, '*.test.js');
  var N: Integer:= 0;
  for var F: string in Tests do
    if SameText(F, 'enginehold.test.js') then
      Inc(N);
  FRec.Add(ID_PRESENT, N = 1, IntToStr(Length(Tests)) + ' test files');
  for var F: string in Tests do
  begin
    var R: TDLProcResult:= TS6.NodeRun([TDLPaths.Repo(TEST_DIR + '\' + F)]);
    FRec.Add(F + ID_PASSES, R.ExitCode = 0, Trim(R.Both));
  end;
end;

procedure TDLT4fs6V165LspbVscodeHoldTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V165LspbVscodeHoldTest.T1V165LspbVscodeHoldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure RegisterIds;
begin
  var Ids: TArray<string>:= [ID_PRESENT];
  for var F: string in TS6.FilesIn(TEST_DIR, '*.test.js') do
    Ids:= Ids + [F + ID_PASSES];
  TC4Registry.Add('T1V165LspbVscodeHoldCheck', Ids);
end;

initialization
  //REGISTRY-BEGIN
  RegisterIds;
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V165LspbVscodeHoldTest);

end.
