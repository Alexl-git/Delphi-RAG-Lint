unit DLT.V250staledbnotice25.Missing;

/// <summary>2.5 STALEDBNOTICE25: a DB copy whose indexed files no longer exist on disk made lint-all scan 0 of them in
/// silence (1395 findings instead of ~80k). lint-all now counts the indexed files that are gone, says so on stderr and
/// in the notices file (notice missing-indexed-files), and when ALL are gone stops with exit 2 and a clear line.
/// m1 the source folder was moved: every indexed file is missing -> exit 2, 'nothing to lint', notice names N of N.
/// m2 one of two indexed files was deleted -> the run goes on, the notice says 1 of 2, the notices file has the row.
/// m3 control: an untouched index prints no missing-indexed-files notice and writes no such row.</summary>
/// <remarks>3 tests. Fixture tests\fixtures\v240\stalereidx24 (StaleApp.dpr + uStale.pas), copied into a private temp
/// folder before it is indexed. Category v250staledbnotice25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>lint-all reports indexed files that are missing on disk.</summary>
  [TestFixture]
  [Category('v250staledbnotice25')]
  TDLTV250staledbnotice25MissingTest = class
  strict private
    FTemp: string;
    function Db: string;
    function SrcDir: string;
    function NoticesFile: string;
    /// <summary>Indexes the fixture project (in SrcDir) into Db.</summary>
    procedure IndexProject;
  public
    /// <summary>Copies the fixture into a fresh temp folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the temp folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>m1: every indexed file is gone (folder moved): exit 2, a clear line, the notice.</summary>
    [Test] procedure M1_MovedSourceFolderStopsWithNotice;
    /// <summary>m2: one indexed file is gone: the run goes on and the notice counts it.</summary>
    [Test] procedure M2_DeletedFileIsCountedInNotice;
    /// <summary>m3: control: an untouched index has no such notice.</summary>
    [Test] procedure M3_UntouchedIndexNoNotice;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Temp;

const
  FIXTURE_DIR = 'tests\fixtures\v240\stalereidx24';
  NOTICE = 'missing-indexed-files';

function TDLTV250staledbnotice25MissingTest.Db: string;
begin
  Result:= TPath.Combine(FTemp, 'miss.sqlite');
end;

function TDLTV250staledbnotice25MissingTest.SrcDir: string;
begin
  Result:= TPath.Combine(FTemp, 'src');
end;

function TDLTV250staledbnotice25MissingTest.NoticesFile: string;
begin
  Result:= TPath.Combine(FTemp, 'notices.json');
end;

procedure TDLTV250staledbnotice25MissingTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v250staledbnotice25', 'Missing');
  TDirectory.CreateDirectory(SrcDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE_DIR)) do
  begin
    TFile.Copy(F, TPath.Combine(SrcDir, TPath.GetFileName(F)));
  end;
end;

procedure TDLTV250staledbnotice25MissingTest.TearDown;
begin
  if TDirectory.Exists(FTemp) then
  begin
    TDirectory.Delete(FTemp, True);
  end;
end;

procedure TDLTV250staledbnotice25MissingTest.IndexProject;
var
  R: TDLRunResult;
begin
  R:= TDLEngine.Run(['index', '--project', TPath.Combine(SrcDir, 'StaleApp.dpr'), '--db', Db], FTemp);
  Assert.AreEqual(0, R.ExitCode, 'index --project: ' + R.Both);
end;

procedure TDLTV250staledbnotice25MissingTest.M1_MovedSourceFolderStopsWithNotice;
var
  R: TDLRunResult;
begin
  IndexProject;
  TDirectory.Move(SrcDir, SrcDir + '-moved');
  R:= TDLEngine.Run(['lint-all', '--db', Db, '--json', '--no-reindex', '--notices-file', NoticesFile], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.AreEqual(2, R.ExitCode, 'nothing to lint is exit 2: ' + R.Both);
  Assert.IsTrue(R.StdErr.Contains('drag-lint: notice: ' + NOTICE), 'the notice is on stderr: ' + R.StdErr);
  Assert.IsTrue(TRegEx.IsMatch(R.StdErr, '(\d+) of \1 indexed file\(s\) are missing on disk \(e\.g\. [^)]+\.(pas|dpr)\)'),
    'N of N, with an example path: ' + R.StdErr);
  Assert.IsTrue(R.StdErr.Contains('nothing to lint'), 'a clear stop line: ' + R.StdErr);
  { 2.5 STALEDBNOTICE25B: the early exit still writes the notices file }
  Assert.IsTrue(TFile.Exists(NoticesFile), 'the notices file is written before the early exit');
  var Notices: string:= TFile.ReadAllText(NoticesFile);
  Assert.IsTrue(Notices.Contains('"rule": "' + NOTICE + '"') and Notices.Contains('"kind": "notice"'), 'the notices file carries the row: ' + Notices);
end;

procedure TDLTV250staledbnotice25MissingTest.M2_DeletedFileIsCountedInNotice;
var
  R: TDLRunResult;
begin
  IndexProject;
  TFile.Delete(TPath.Combine(SrcDir, 'uStale.pas'));
  R:= TDLEngine.Run(['lint-all', '--db', Db, '--json', '--no-reindex', '--notices-file', NoticesFile], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.AreNotEqual(2, R.ExitCode, 'a partly missing index still lints what is left: ' + R.Both);
  Assert.IsTrue(TRegEx.IsMatch(R.StdErr, '1 of \d+ indexed file\(s\) are missing on disk \(e\.g\. [^)]+uStale\.pas\)'),
    'the notice counts the one deleted file: ' + R.StdErr);
  Assert.IsFalse(R.StdOut.Contains(NOTICE), 'a notice is no finding: ' + R.StdOut);
  var Notices: string:= TFile.ReadAllText(NoticesFile);
  Assert.IsTrue(Notices.Contains('"rule": "' + NOTICE + '"') and Notices.Contains('"missing": 1') and Notices.Contains('"kind": "notice"'),
    'the notices file carries the row: ' + Notices);
end;

procedure TDLTV250staledbnotice25MissingTest.M3_UntouchedIndexNoNotice;
var
  R: TDLRunResult;
begin
  IndexProject;
  R:= TDLEngine.Run(['lint-all', '--db', Db, '--json', '--no-reindex', '--notices-file', NoticesFile], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsFalse(R.StdErr.Contains(NOTICE), 'no notice over an untouched index: ' + R.StdErr);
  Assert.IsFalse(TFile.ReadAllText(NoticesFile).Contains(NOTICE), 'no row in the notices file');
  Assert.IsTrue(R.StdOut.TrimLeft.StartsWith('['), 'a JSON array is written: ' + R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV250staledbnotice25MissingTest);

end.
