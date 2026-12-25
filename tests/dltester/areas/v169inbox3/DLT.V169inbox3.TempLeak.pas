unit DLT.V169inbox3.TempLeak;

/// <summary>1.69 INBOX3 item 3 (docs\INBOX-test-temp-dl-folder-leak.md): the rg-fib unit-test exe deletes its
/// dl-rgfib-&lt;pid&gt; scratch folder when it ends.</summary>
/// <remarks>
/// <para>tests\fieldrepo\v163\rg-fib\FibTests.dpr is built with dcc64 in a scratch folder and run with TEMP / TMP
/// pointing at an empty folder of its own; after the run that folder holds no dl-* item (it used to keep
/// dl-rgfib-&lt;pid&gt;, one per run, in the real TEMP when a PowerShell runner started it). Positive control: the
/// run reached its SUMMARY line with fail=0, so the tests that need the folder did run. The battery-level net
/// (DLT.TempGrowth watches dl-*) is pinned by the t4cs1 twin's P2. Category v169inbox3.</para>
/// <para>Needs the Delphi toolchain (rsvars.bat); without it the test fails with that reason.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>FibTests.exe leaves no dl-* folder in its TEMP.</summary>
  [TestFixture]
  [Category('v169inbox3')]
  TDLTV169Inbox3TempLeakTest = class
  public
    /// <summary>Build, run, then the run's TEMP is empty of dl-* items and the summary says fail=0.</summary>
    [Test] procedure FibTestsLeavesNoDlFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  SRC = 'tests\fieldrepo\v163\rg-fib';
  NS = '-NSSystem;Winapi;System.Win;Data;FireDAC';
  BUILD_ERR_RX = '\[dcc\w*\] Error|: error | Error: | Fatal: ';
  RUN_TIMEOUT_MS = 300000;
  LEAK_MASK = 'dl-*';

/// <summary>Runs pExe with TEMP / TMP set to pTemp for the child only; the parent's values come back afterwards.</summary>
function RunWithTemp(const pExe, pWork, pTemp: string): TDLProcResult;
begin
  var OldTemp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok the test points the CHILD's TEMP at its scratch folder and restores the parent's value afterwards
  var OldTmp: string:= GetEnvironmentVariable('TMP');  // dl-hyg:ok restored after the child run, see OldTemp
  SetEnvironmentVariable('TEMP', PChar(pTemp));
  SetEnvironmentVariable('TMP', PChar(pTemp));
  try
    Result:= TDLProcess.Run(pExe, [], pWork, RUN_TIMEOUT_MS);
  finally
    SetEnvironmentVariable('TEMP', PChar(OldTemp));
    SetEnvironmentVariable('TMP', PChar(OldTmp));
  end;
end;

procedure TDLTV169Inbox3TempLeakTest.FibTestsLeavesNoDlFolder;
begin
  Assert.IsTrue(TT4eDcc.Available, 'rsvars.bat not found (no Delphi toolchain)');
  var Work: string:= TDLWorkDir.New('v169inbox3leak');
  try
    var TDir: string:= TPath.Combine(Work, 'tests');
    TDirectory.CreateDirectory(TPath.Combine(TDir, 'dcu'));
    TFile.Copy(TDLPaths.Repo(SRC + '\FibTests.dpr'), TPath.Combine(TDir, 'FibTests.dpr'), True);
    var B: TDLProcResult:= TT4e10.GatedBat(Work, 'bt.bat', ['cd /D "' + TDir + '"',
      'dcc64 -B -NUdcu -E. -U"' + TDLPaths.Repo('src\sql') + ';' + TDLPaths.Repo('src\core') + '" ' + NS + ' FibTests.dpr']);
    Assert.IsTrue(B.StdOut.Contains('BUILD_EXITCODE=0') and not TRegEx.IsMatch(B.StdOut, BUILD_ERR_RX),
      'FibTests.dpr builds: ' + B.StdOut);
    var ChildTemp: string:= TPath.Combine(Work, 'childtemp');
    TDirectory.CreateDirectory(ChildTemp);
    var R: TDLProcResult:= RunWithTemp(TPath.Combine(TDir, 'FibTests.exe'), Work, ChildTemp);
    Assert.IsTrue((R.ExitCode = 0) and TRegEx.IsMatch(R.StdOut, 'SUMMARY pass=[1-9]\d* fail=0\b'),
      'control: FibTests ran to SUMMARY fail=0: ' + R.Both);
    var Left: TArray<string>:= TDirectory.GetFileSystemEntries(ChildTemp, LEAK_MASK);
    Assert.AreEqual(0, Integer(Length(Left)), 'dl-* left in the child TEMP: ' + string.Join(', ', Left));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169Inbox3TempLeakTest);

end.