unit DLT.V230lintdir2.DbOpens;

/// <summary>2.3 LINTDIR2: `lint &lt;dir&gt; --db X` opens the membership reader of each candidate DB once for the whole
/// directory, not once per file. Under DRAGLINT_PROFILE the run prints `[lint-dir] membership-db-opens N (files M)`.</summary>
/// <remarks>Fixture: three tests\lint copies, indexed into a scratch DB. The run must report N &lt;= 2 for M = 3 files; the base engine opens once per file per candidate (N &gt;= 3) or prints no
/// counter. Category v230lintdir2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Directory lint membership opens (LINTDIR2).</summary>
  [TestFixture]
  [Category('v230lintdir2')]
  TDLV230lintdir2DbOpensTest = class
  strict private
    FDir: string;
    FMember: string;
    FOut: string;
  public
    /// <summary>Stages three files and a DB, runs the directory lint under the profiler.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>RED on 2.2: a DB that holds the files is opened once per file (3), or the counter is absent.</summary>
    [Test] procedure MemberDbIsOpenedOnceForTheDirectory;
    /// <summary>CONTROL: the kept-open reader still answers "member" for every file, so all three files are linted and reported.</summary>
    [Test] procedure EveryFileIsStillLinted;
    /// <summary>CONTROL: the counter line names all three files, so a 1 is not a run that skipped the loop.</summary>
    [Test] procedure CounterLineCoversAllFiles;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T3s1.Common;

const
  Names: array[0..2] of string = ('raise-in-destructor', 'try-except-swallowed', 'weak-hash-for-secret');
  MAX_OPENS = 2;
  SHOWN_CHARS = 300;
  PATTERN = 'membership-db-opens (\d+) \(files (\d+)\)';

function OpensOf(const pErr: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pErr, PATTERN);
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

procedure TDLV230lintdir2DbOpensTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v230lintdir2');
  var Src: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(Src);
  for var N: string in Names do
    TFile.Copy(TDLPaths.Repo('tests\lint\' + N + '.pas'), TPath.Combine(Src, N + '.pas'), True);
  var DbA: string:= TPath.Combine(FDir, 'member.sqlite');
  TDLProcess.Run(TT3.Exe, ['index', Src, '--db', DbA], FDir);
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', Src, '--db', DbA, '--json'], FDir);
    FMember:= R.StdErr;
    FOut:= R.StdOut;
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

procedure TDLV230lintdir2DbOpensTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV230lintdir2DbOpensTest.MemberDbIsOpenedOnceForTheDirectory;
begin
  var N: Integer:= OpensOf(FMember);
  Assert.IsTrue(InRange(N, 1, MAX_OPENS), Format('opens=%d: %s', [N, FMember]));
end;

procedure TDLV230lintdir2DbOpensTest.EveryFileIsStillLinted;
begin
  for var N: string in Names do
    Assert.IsTrue(FMember.Contains(N + '.pas') or FOut.Contains(N + '.pas'), N + ' missing: ' + FOut.Substring(0, Min(SHOWN_CHARS, FOut.Length)));
end;

procedure TDLV230lintdir2DbOpensTest.CounterLineCoversAllFiles;
begin
  Assert.IsTrue(TRegEx.IsMatch(FMember, 'membership-db-opens \d+ \(files 3\)'), FMember);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230lintdir2DbOpensTest);

end.
