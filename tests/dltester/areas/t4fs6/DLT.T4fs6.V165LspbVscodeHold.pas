unit DLT.T4fs6.V165LspbVscodeHold;

/// <summary>Twin of run_v165_LSPB_vscode_hold.ps1 (LSP-B, 1.65), the part that does not need node: the extension's enginehold.test.js exists beside
/// the other test\*.test.js files the runner executes (a change to the engine hold or the stand-down must not go untested again: up to 1.64 no
/// battery runner ran enginehold.test.js).</summary>
/// <remarks>1 test, 1:1 with the runner's `enginehold.test.js present` Check. EDITOR-ONLY (node, never run): every `&lt;name&gt;.test.js passes` check
/// (closeDecision, mayStart, STAND_DOWN_METHOD and the extension.js wiring live in the JS tests). PARTIAL. Category t4fs6.</remarks>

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
  System.IOUtils,
  DLT.Paths;

const
  ID_PRESENT = 'enginehold.test.js present';

procedure TDLT4fs6V165LspbVscodeHoldTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Dir: string:= TDLPaths.Repo('editors\vscode\drag-lint\test');
  var Tests: TArray<string>:= (if TDirectory.Exists(Dir) then TDirectory.GetFiles(Dir, '*.test.js') else nil);
  var N: Integer:= 0;
  for var F: string in Tests do
    if SameText(TPath.GetFileName(F), 'enginehold.test.js') then
      Inc(N);
  FRec.Add(ID_PRESENT, N = 1, IntToStr(Length(Tests)) + ' test files');
end;

procedure TDLT4fs6V165LspbVscodeHoldTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V165LspbVscodeHoldTest.T1V165LspbVscodeHoldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V165LspbVscodeHoldCheck', [ID_PRESENT]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V165LspbVscodeHoldTest);

end.
