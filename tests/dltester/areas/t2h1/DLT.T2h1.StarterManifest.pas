unit DLT.T2h1.StarterManifest;

/// <summary>The installer's starter drag-lint.json (zero sections) and a missing manifest are both accepted quietly by an engine copy: `resolve-dbs --platform Win64`, `index --all --dry-run` and `index --all` exit 0 with no WARNING / 'could not parse', and a control manifest with "indexes":[] DOES print the warning.</summary>
/// <remarks>Twin of tests\autotest\run_starter_manifest.ps1 (10 tests, same expectations). The engine copy (exe, tree-sitter DLLs, rules\) lives in the test's scratch folder with the manifest beside it and runs as a child process (TDLProcess) with that folder as working directory; it touches no real index. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_starter_manifest.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1StarterManifestTest = class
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
    procedure H1StarterManifestCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process;

function CopyRun(const pCopy, pWork: string; const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(pCopy, pArgs, pWork);
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

function BadText(const pText: string): Boolean;
begin
  Result:= C4Rx(pText, 'WARNING|could not parse');
end;

procedure TDLT2h1StarterManifestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hstarter');
  try
    var SrcDir: string:= TPath.GetDirectoryName(TDLPaths.EngineExe);
    var Work: string:= Fx.P('eng');
    TDirectory.CreateDirectory(Work);
    TFile.Copy(TDLPaths.EngineExe, TPath.Combine(Work, 'drag-lint.exe'));
    for var D: string in TDirectory.GetFiles(SrcDir, 'tree-sitter*.dll') do
      TFile.Copy(D, TPath.Combine(Work, TPath.GetFileName(D)));
    TDirectory.Copy(TPath.Combine(SrcDir, 'rules'), TPath.Combine(Work, 'rules'));
    var Copy: string:= TPath.Combine(Work, 'drag-lint.exe');
    var Manifest: string:= TPath.Combine(Work, 'drag-lint.json');
    var Cmds: TArray<TArray<string>>:= [['resolve-dbs', '--platform', 'Win64'], ['index', '--all', '--dry-run'], ['index', '--all']];
    TFile.Copy(TDLPaths.Repo('installer\drag-lint.starter.json'), Manifest);
    for var N: Integer:= 1 to 3 do  // dl:ok magic-literal@50a1 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    begin
      var Code: Integer;
      var O: string:= CopyRun(Copy, Work, Cmds[N - 1], Code);
      FRec.Add('S' + IntToStr(N), Code = 0, 'starter manifest, ' + string.Join(' ', Cmds[N - 1]) + ': exit=' + IntToStr(Code) + ' ' + O);
      FRec.Add('S' + IntToStr(N) + 'b', not BadText(O), 'starter manifest, ' + string.Join(' ', Cmds[N - 1]) + ' warned: ' + O);
    end;
    TFile.Delete(Manifest);
    for var N: Integer:= 1 to 3 do  // dl:ok magic-literal@50a1 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    begin
      var Code: Integer;
      var O: string:= CopyRun(Copy, Work, Cmds[N - 1], Code);
      FRec.Add('N' + IntToStr(N), Code = 0, 'no manifest, ' + string.Join(' ', Cmds[N - 1]) + ': exit=' + IntToStr(Code) + ' ' + O);
    end;
    TFile.WriteAllText(Manifest, '{"settings":{},"indexes":[]}', TEncoding.ASCII);
    var CtrlCode: Integer;
    var Ctrl: string:= CopyRun(Copy, Work, Cmds[0], CtrlCode);
    FRec.Add('C1', BadText(Ctrl), 'a malformed "indexes":[] printed no warning (the S checks cannot fire): ' + Ctrl);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1StarterManifestTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1StarterManifestTest.H1StarterManifestCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1StarterManifestCheck', ['S1', 'S1b', 'S2', 'S2b', 'S3', 'S3b', 'N1', 'N2', 'N3', 'C1']);
  TDUnitX.RegisterTestFixture(TDLT2h1StarterManifestTest);

end.
