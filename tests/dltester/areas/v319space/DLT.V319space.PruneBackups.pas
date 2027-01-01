unit DLT.V319space.PruneBackups;

/// <summary>tools\reparse-libraries.ps1 -PruneBackups: the newest pair of library backups stays, older ones go, and only after a green release check.</summary>
/// <remarks>Dummy files of a few bytes in a scratch folder; no library and no index is opened. Category v319space.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Old library backups.</summary>
  [TestFixture]
  [Category('v319space')]
  TDLTV319PruneBackupsTest = class
  strict private
    FDir: string;
    procedure Put(const pName: string; pDaysOld: Double);
    procedure PutPair(const pBackup: string; pDaysOld: Double);
    procedure PutReport(const pLastLine: string; pDaysOld: Double);
    function Names: string;
    function Prune(const pArgs: array of string): TDLProcResult;
  public
    /// <summary>Two live libraries, three pairs of backups (the oldest with its -wal) and files that are no backup of them.</summary>
    [Setup] procedure Setup;
    /// <summary>Hands the folder back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A dry run names each file that would go and that stays, and deletes nothing, also with a green report.</summary>
    [Test] procedure DryRunNamesAndKeepsAll;
    /// <summary>With a green report only the newest pair is left; the live libraries and every other file are untouched.</summary>
    [Test] procedure GreenReportLeavesNewestPair;
    /// <summary>No report, a red one, one that is only half green and one from before the newest backup: exit 6, nothing deleted.</summary>
    /// <param name="pLastLine">The last line of the report; '' = no report.</param>
    /// <param name="pDaysOld">Its age.</param>
    [Test]
    [TestCase('Missing', '|0', '|')]
    [TestCase('Red', 'REPARSE ACCEPTANCE: FAIL (2 red row(s))|0', '|')]
    [TestCase('LiveRed', 'RENEW DONE, but the live check is red: read accept\live-why|0', '|')]
    [TestCase('ReparseOnly', 'REPARSE DONE|0', '|')]
    [TestCase('Old', 'REPARSE ACCEPTANCE: PASS|5', '|')]
    procedure NotGreenRefuses(const pLastLine: string; pDaysOld: Double);
    /// <summary>A newer backup of one platform alone is no pair: it stays, and so does the newest whole pair.</summary>
    [Test] procedure NewerSingleStays;
    /// <summary>Without a whole pair, or without a live library, nothing goes.</summary>
    /// <param name="pRemove">The file that is missing.</param>
    [Test]
    [TestCase('NoPair', 'library-Win32-D13.sqlite.before-*')]
    [TestCase('NoLive', 'library-Win64-D13.sqlite')]
    procedure NothingWithoutPairOrLive(const pRemove: string);
    /// <summary>A file that is held open stays, is named, and the exit code is 1; the others are deleted.</summary>
    [Test] procedure HeldFileIsNamed;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.WorkDir;

const
  LIMIT_MS = 120_000;
  EXIT_LEFT = 1;
  EXIT_REFUSED = 6;
  LIVE = 'library-Win32-D13.sqlite library-Win64-D13.sqlite';
  OTHERS = 'library-D5.sqlite library-D5.sqlite.before-1 library-Win64-D13 library-Win64-D13.sqlite.fresh notes.before-210.txt';
  NEWEST = 'library-Win32-D13.sqlite.before-2150 library-Win64-D13.sqlite.before-2150';
  OLDER = 'library-Win32-D13.sqlite.before-2120 library-Win32-D13.sqlite.before-fresh library-Win32-D13.sqlite.before-fresh-wal ' +
    'library-Win64-D13.sqlite.before-2120 library-Win64-D13.sqlite.before-fresh';

function Sorted(const pNames: string): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Delimiter:= ' ';
    L.DelimitedText:= pNames.Trim;
    L.Sort;
    Result:= L.DelimitedText;
  finally
    L.Free;
  end;
end;

procedure TDLTV319PruneBackupsTest.Put(const pName: string; pDaysOld: Double);
begin
  var F: string:= TPath.Combine(FDir, pName);
  TFile.WriteAllText(F, pName, TEncoding.ASCII);
  TFile.SetLastWriteTime(F, Now - pDaysOld);
end;

procedure TDLTV319PruneBackupsTest.PutPair(const pBackup: string; pDaysOld: Double);
begin
  Put('library-Win32-D13.sqlite.before-' + pBackup, pDaysOld);
  Put('library-Win64-D13.sqlite.before-' + pBackup, pDaysOld - 0.01);
end;

procedure TDLTV319PruneBackupsTest.PutReport(const pLastLine: string; pDaysOld: Double);
begin
  var F: string:= FDir + '-report.txt';
  TFile.WriteAllText(F, '== 1. row counts =='#13#10 + pLastLine + #13#10#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTime(F, Now - pDaysOld);
end;

function TDLTV319PruneBackupsTest.Names: string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(FDir) do Result:= Result + ' ' + ExtractFileName(F);
  Result:= Sorted(Result);
end;

function TDLTV319PruneBackupsTest.Prune(const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', TDLPaths.Repo('tools\reparse-libraries.ps1'), '-PruneBackups', '-LibraryDir', FDir];
  for var S: string in pArgs do A:= A + [S];
  Result:= TDLProcess.Run('pwsh.exe', A, FDir, LIMIT_MS);
end;

procedure TDLTV319PruneBackupsTest.Setup;
begin
  FDir:= TPath.Combine(TDLWorkDir.New('v319prune'), 'lib');
  TDirectory.CreateDirectory(FDir);
  for var N: string in (LIVE + ' ' + OTHERS).Split([' ']) do Put(N, 9);
  PutPair('fresh', 8);
  Put('library-Win32-D13.sqlite.before-fresh-wal', 8);
  PutPair('2120', 4);
  PutPair('2150', 2);
end;

procedure TDLTV319PruneBackupsTest.TearDown;
begin
  TDLWorkDir.Drop(ExtractFileDir(FDir));
end;

procedure TDLTV319PruneBackupsTest.DryRunNamesAndKeepsAll;
begin
  PutReport('REPARSE ACCEPTANCE: PASS', 0);
  var Before: string:= Names;
  var R: TDLProcResult:= Prune(['-DryRun', '-ReleaseCheck', FDir + '-report.txt']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.AreEqual(Before, Names, 'nothing deleted');
  for var N: string in OLDER.Split([' ']) do Assert.Contains(R.StdOut, 'DELETE ' + TPath.Combine(FDir, N) + #13#10);
  for var N: string in NEWEST.Split([' ']) do Assert.Contains(R.StdOut, 'KEEP   ' + TPath.Combine(FDir, N) + #13#10);
  Assert.DoesNotContain(R.StdOut, 'library-D5', 'another library is not its business');
  Assert.Contains(R.StdOut, 'BACKUPS keep 2 file(s)');
  Assert.Contains(R.StdOut, 'older 5 file(s)');
  Assert.Contains(R.StdOut, 'DRY RUN: nothing was deleted');
end;

procedure TDLTV319PruneBackupsTest.GreenReportLeavesNewestPair;
begin
  PutReport('REPARSE ACCEPTANCE: PASS', 0);
  var R: TDLProcResult:= Prune(['-ReleaseCheck', FDir + '-report.txt']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.AreEqual(Sorted(LIVE + ' ' + OTHERS + ' ' + NEWEST), Names, R.Both);
  R:= Prune(['-ReleaseCheck', FDir + '-report.txt']);
  Assert.AreEqual(0, R.ExitCode, 'a second run has nothing to do; ' + R.Both);
  Assert.AreEqual(Sorted(LIVE + ' ' + OTHERS + ' ' + NEWEST), Names, R.Both);
end;

procedure TDLTV319PruneBackupsTest.NotGreenRefuses(const pLastLine: string; pDaysOld: Double);
begin
  if pLastLine <> '' then PutReport(pLastLine, pDaysOld);
  var Before: string:= Names;
  var R: TDLProcResult:= Prune(['-ReleaseCheck', FDir + '-report.txt']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'PRUNE REFUSED, nothing was deleted');
  Assert.AreEqual(Before, Names);
end;

procedure TDLTV319PruneBackupsTest.NewerSingleStays;
begin
  Put('library-Win64-D13.sqlite.before-2160', 1);
  PutReport('RENEW DONE', 0);
  var R: TDLProcResult:= Prune(['-ReleaseCheck', FDir + '-report.txt']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.AreEqual(Sorted(LIVE + ' ' + OTHERS + ' ' + NEWEST + ' library-Win64-D13.sqlite.before-2160'), Names, R.Both);
end;

procedure TDLTV319PruneBackupsTest.NothingWithoutPairOrLive(const pRemove: string);
begin
  for var F: string in TDirectory.GetFiles(FDir, pRemove) do
    if SameText(ExtractFileName(F), pRemove) or pRemove.Contains('*') then TFile.Delete(F);
  PutReport('REPARSE ACCEPTANCE: PASS', 0);
  var Before: string:= Names;
  var R: TDLProcResult:= Prune(['-ReleaseCheck', FDir + '-report.txt']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'so every backup stays');
  Assert.AreEqual(Before, Names, R.Both);
end;

procedure TDLTV319PruneBackupsTest.HeldFileIsNamed;
const
  HELD = 'library-Win32-D13.sqlite.before-2120';
begin
  PutReport('REPARSE ACCEPTANCE: PASS', 0);
  var R: TDLProcResult;
  var S: TFileStream:= TFileStream.Create(TPath.Combine(FDir, HELD), fmOpenRead or fmShareDenyNone);
  try
    R:= Prune(['-ReleaseCheck', FDir + '-report.txt']);
  finally
    S.Free;
  end;
  Assert.AreEqual(EXIT_LEFT, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'LEFT ' + TPath.Combine(FDir, HELD));
  Assert.AreEqual(Sorted(LIVE + ' ' + OTHERS + ' ' + NEWEST + ' ' + HELD), Names, R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV319PruneBackupsTest);

end.
