unit DLT.T2c1.CompareRunFolder;

/// <summary>`compare` writes its new run's chart bundle to a PER-RUN folder (compare-run-yyyymmdd-hhmmss-pid) under
/// the shared reports folder, not straight into it, and `compare --out-root` puts that per-run folder under
/// the chosen root and touches no shared folder.</summary>
/// <remarks>Twin of tests\autotest\run_compare_run_folder.ps1 (9 Checks -> 9 tests, same expectations). The
/// engine runs as a SPAWNED process (a one-line .bat in the scratch folder points the child's temp folders at a
/// private folder, so the machine's shared reports folder is never read or written, and sets
/// DRAGLINT_ASK_REPORT to a script that does not exist, so a fall-back to PowerShell could not pass, and
/// DRAGLINT_DOT to DLT.DotExe: `ask` needs Graphviz; without it the ask-dependent tests report SKIP with DotSkipReason).
/// Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_compare_run_folder.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cCompareRunFolderTest = class
  strict private
    FWork: string;
    FIndexExit: Integer;
    FAskExit: Integer;
    FBundleDirs: Integer;
    FSameExit: Integer;
    FSameErr: string;
    FRunFolders: Integer;
    FTopNames: string;
    FLooseFolders: Integer;
    FRunFolderFiles: Integer;
    FRootExit: Integer;
    FRootErr: string;
    FChosenFolders: Integer;
    FSharedExists: Boolean;
    FSkip: string;  // non-empty: no Graphviz dot.exe on this machine, the ask-dependent tests report SKIP
    function Skipped: Boolean;
  public
    /// <summary>Runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Setup: the fixture indexes (exit 0).</summary>
    [Test] procedure SetupIndexExitsZero;
    /// <summary>Control: ask --out-root writes its bundle there.</summary>
    [Test] procedure ControlAskWritesBundleUnderOutRoot;
    /// <summary>Control: compare of an unchanged project exits 0.</summary>
    [Test] procedure ControlCompareSameExitsZero;
    /// <summary>The new run made exactly one per-run folder.</summary>
    [Test] procedure ExactlyOnePerRunFolder;
    /// <summary>No bundle is written straight into the shared folder.</summary>
    [Test] procedure NoLooseBundleInSharedFolder;
    /// <summary>The per-run folder holds the bundle.</summary>
    [Test] procedure PerRunFolderHoldsBundle;
    /// <summary>E12b: compare --out-root is accepted and exits 0.</summary>
    [Test] procedure OutRootAcceptedExitsZero;
    /// <summary>E12b: the per-run folder is made under --out-root.</summary>
    [Test] procedure PerRunFolderUnderOutRoot;
    /// <summary>E12b: nothing is written to the shared temp folder.</summary>
    [Test] procedure NothingWrittenToSharedFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.DotExe,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  CHILD_TIMEOUT_MS = 180000;

type
  TChild = record
    ExitCode: Integer;
    Out: string;
    Err: string;
  end;

procedure TDLT2cCompareRunFolderTest.SetupFixture;
var
  Tmp: string;
  Bat: string;

  function Child(const pArgs: array of string): TChild;
  begin
    var Lines: TStringList:= TStringList.Create;
    try
      Lines.Add('@echo off');
      Lines.Add('set "TEMP=' + Tmp + '"');
      Lines.Add('set "TMP=' + Tmp + '"');
      Lines.Add('set "DRAGLINT_ASK_REPORT=' + TPath.Combine(FWork, 'no-such-Ask-Report.ps1') + '"');
      Lines.Add('set "DRAGLINT_DOT=' + DotExe + '"');
      var Cmd: string:= '"' + TDLPaths.EngineExe + '"';
      for var A: string in pArgs do
        Cmd:= Cmd + ' "' + A + '"';
      Lines.Add(Cmd);
      Lines.Add('exit /b %ERRORLEVEL%');
      TDLWorkDir.WriteAsciiCrlf(Bat, Lines.Text);
    finally
      Lines.Free;
    end;
    var P: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], FWork, CHILD_TIMEOUT_MS);
    Result.ExitCode:= P.ExitCode;
    Result.Out:= P.StdOut;
    Result.Err:= P.StdErr;
  end;

begin
  FWork:= TDLWorkDir.New('cmprunfolder');
  if DotExe = '' then
  begin
    FSkip:= DotSkipReason;
    Exit;
  end;
  var PDir: string:= TPath.Combine(FWork, 'proj');
  Tmp:= TPath.Combine(FWork, 'tmp');
  Bat:= TPath.Combine(FWork, 'child.bat');
  TDirectory.CreateDirectory(Tmp);
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\compare-verb'), PDir);
  var Proj: string:= TPath.Combine(PDir, 'Cmp.dproj');
  var Db: string:= TPath.Combine(FWork, 'cmp.sqlite');

  FIndexExit:= Child(['index', '--project', Proj, '--db', Db]).ExitCode;
  var Bundles: string:= TPath.Combine(FWork, 'bundles');
  var Ask: TChild:= Child(['ask', 'who-writes', '--target', 'Unit1.TFoo.FName', '--project', Proj, '--db', Db, '--plain', '--out-root', Bundles]);
  FAskExit:= Ask.ExitCode;
  FBundleDirs:= 0;
  if TDirectory.Exists(Bundles) then
    FBundleDirs:= Length(TDirectory.GetDirectories(Bundles));
  var Old: string:= TPath.Combine(FWork, 'old.txt');
  TFile.WriteAllText(Old, Ask.Out);

  var Same: TChild:= Child(['compare', '--old', Old, '--db', Db]);
  FSameExit:= Same.ExitCode;
  FSameErr:= Same.Err;
  var Shared: string:= TPath.Combine(Tmp, 'drag-lint-reports');
  FRunFolders:= 0;
  FLooseFolders:= 0;
  FTopNames:= '';
  FRunFolderFiles:= 0;
  if TDirectory.Exists(Shared) then
    for var D: string in TDirectory.GetDirectories(Shared) do
    begin
      var N: string:= TPath.GetFileName(D);
      FTopNames:= FTopNames + N + ', ';
      if TRegEx.IsMatch(N, '^compare-run-\d{8}-\d{6}-\d+$') then
      begin
        Inc(FRunFolders);
        FRunFolderFiles:= Length(TDirectory.GetFiles(D, '*', TSearchOption.soAllDirectories));
      end
      else if not N.StartsWith('compare-run-') then
        Inc(FLooseFolders);
    end;

  if TDirectory.Exists(Shared) then
    TDirectory.Delete(Shared, True);
  var Root: string:= TPath.Combine(FWork, 'chosen-root');
  var RootRun: TChild:= Child(['compare', '--old', Old, '--db', Db, '--out-root', Root]);
  FRootExit:= RootRun.ExitCode;
  FRootErr:= RootRun.Err;
  FChosenFolders:= 0;
  if TDirectory.Exists(Root) then
    for var D: string in TDirectory.GetDirectories(Root) do
      if TPath.GetFileName(D).StartsWith('compare-run-') then
        Inc(FChosenFolders);
  FSharedExists:= TDirectory.Exists(Shared);
end;

procedure TDLT2cCompareRunFolderTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLT2cCompareRunFolderTest.Skipped: Boolean;
begin
  Result:= FSkip <> '';
  if Result then
    Assert.Pass('SKIP: ' + FSkip);
end;

procedure TDLT2cCompareRunFolderTest.SetupIndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'setup: index the fixture, exit code');
end;

procedure TDLT2cCompareRunFolderTest.ControlAskWritesBundleUnderOutRoot;
begin
  if Skipped then Exit;
  Assert.AreEqual(0, FAskExit, 'ask exit code');
  Assert.IsTrue(FBundleDirs >= 1, 'ask --out-root wrote a bundle folder under the given root');
end;

procedure TDLT2cCompareRunFolderTest.ControlCompareSameExitsZero;
begin
  if Skipped then Exit;
  Assert.AreEqual(0, FSameExit, 'compare of an unchanged project, exit code; stderr: ' + FSameErr);
end;

procedure TDLT2cCompareRunFolderTest.ExactlyOnePerRunFolder;
begin
  if Skipped then Exit;
  Assert.AreEqual(1, FRunFolders, 'per-run folders made by the new run; top: ' + FTopNames);
end;

procedure TDLT2cCompareRunFolderTest.NoLooseBundleInSharedFolder;
begin
  Assert.AreEqual(0, FLooseFolders, 'bundles written straight into the shared folder; top: ' + FTopNames);
end;

procedure TDLT2cCompareRunFolderTest.PerRunFolderHoldsBundle;
begin
  if Skipped then Exit;
  Assert.AreEqual(1, FRunFolders, 'a per-run folder exists');
  Assert.IsTrue(FRunFolderFiles >= 1, 'the per-run folder holds the bundle (files: ' + IntToStr(FRunFolderFiles) + ')');
end;

procedure TDLT2cCompareRunFolderTest.OutRootAcceptedExitsZero;
begin
  if Skipped then Exit;
  Assert.AreEqual(0, FRootExit, 'compare --out-root exit code; stderr: ' + FRootErr);
end;

procedure TDLT2cCompareRunFolderTest.PerRunFolderUnderOutRoot;
begin
  if Skipped then Exit;
  Assert.AreEqual(1, FChosenFolders, 'per-run folders made under --out-root');
end;

procedure TDLT2cCompareRunFolderTest.NothingWrittenToSharedFolder;
begin
  Assert.IsFalse(FSharedExists, 'the shared temp reports folder must not exist after compare --out-root');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cCompareRunFolderTest);

end.
