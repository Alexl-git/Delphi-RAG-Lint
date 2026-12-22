unit DLT.T220psf22f.AncestryNameCollision;

/// <summary>Twin of run_ancestry_name_collision.ps1: a RECORD sharing a class's name must not decide an ancestry question (IsDescendantOf('TTimer','TComponent') is True although a record TTimer sorts first), and the three controls (absent ancestor, record-only name, unknown name) stay False.</summary>
/// <remarks>Builds tests\AncestryNameCollisionTests.dpr with dcc64 under the t4e compiler gate (the runner read the same -U / -NS from drag-lint.dproj), stages the tree-sitter DLLs and runs the harness from its own folder; one test per PASS line of the harness plus the exit code. Category t220psf22f.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ancestry_name_collision.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psf22f')]
  TDLT220psf22fAncestryNameCollisionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds and runs the harness once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1AncestryNameCollisionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e6.Common;

function CheckIds: TArray<string>;
begin
  Result:= [
    'the harness compiles (dcc64)',
    'TTimer IS a TComponent, despite a record of the same name sorting first',
    'TTimer is NOT a descendant of an absent ancestor',
    'a name that is ONLY a record is still not a TComponent',
    'an entirely unknown name is not a TComponent',
    'the harness exits 0 with a summary line of 0 failed'];
end;

procedure TDLT220psf22fAncestryNameCollisionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t220psf22fanc');
  try
    var Dir: string:= Fx.P('build');
    TDirectory.CreateDirectory(Dir);
    var Text: string:= TFile.ReadAllText(TDLPaths.Repo('tests\AncestryNameCollisionTests.dpr'), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'AncestryNameCollisionTests.dpr'), Text.Replace('''..\src\', '''' + TDLPaths.Repo('src') + '\'), TEncoding.ASCII);
    var B: TDLProcResult:= TT4eDcc.Dcc64(Dir, 'AncestryNameCollisionTests.dpr', TT4e6.CliDccArgs);
    var Built: Boolean:= B.StdOut.Contains('BUILD_EXITCODE=0');
    FRec.Add('the harness compiles (dcc64)', Built, TrimRight(Copy(B.StdOut, 1, 400)));  // dl:ok large-magic-number@6d56 -- test code: size/timeout literal used once in this check, a named constant adds nothing
    var Out: string:= '';
    var Code: Integer:= -1;
    if Built then
    begin
      TT4e6.CopyTreeSitterDlls(TPath.Combine(Dir, 'bin'));
      var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Dir, 'bin\AncestryNameCollisionTests.exe'), [], TPath.Combine(Dir, 'bin'), 120000);  // dl:ok large-magic-number@80ab -- test code: size/timeout literal used once in this check, a named constant adds nothing
      Out:= R.StdOut;
      Code:= R.ExitCode;
    end;
    for var Id: string in CheckIds do
      if (Id <> 'the harness compiles (dcc64)') and not Id.StartsWith('the harness exits') then
        FRec.Add(Id, TRegEx.IsMatch(Out, '(?m)^PASS\s+' + TRegEx.Escape(Id) + '\s*$'), Copy(Out, 1, 400));  // dl:ok large-magic-number@37c3 -- test code: size/timeout literal used once in this check, a named constant adds nothing
    FRec.Add('the harness exits 0 with a summary line of 0 failed', (Code = 0) and TRegEx.IsMatch(Out, '(\d+) passed, 0 failed'), 'exit=' + IntToStr(Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psf22fAncestryNameCollisionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psf22fAncestryNameCollisionTest.T1AncestryNameCollisionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1AncestryNameCollisionCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT220psf22fAncestryNameCollisionTest);

end.
