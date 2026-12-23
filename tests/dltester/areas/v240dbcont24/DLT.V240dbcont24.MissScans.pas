unit DLT.V240dbcont24.MissScans;

/// <summary>2.4 DBCONT24: `lint &lt;dir&gt; --db X` where X holds ONE of the directory's files and misses the rest.
/// A miss used to cost a case-insensitive scan and a file-name scan of the files table per file; the probe now loads
/// the table once. Under DRAGLINT_PROFILE the run prints `[lint-dir] membership-scans N (files M)`.</summary>
/// <remarks>Fixture: one tests\lint file indexed into a scratch DB, six other copies linted beside it. Base engine: N &gt;= 12.
/// Category v240dbcont24.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Directory lint membership scans (DBCONT24).</summary>
  [TestFixture]
  [Category('v240dbcont24')]
  TDLV240dbcont24MissScansTest = class
  strict private
    FErr: string;
    FOut: string;
    FDir: string;
  public
    /// <summary>Stages the DB (one file) and the directory (seven files), runs the directory lint under the profiler.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>RED on 2.3: six misses cost two scans each (N &gt;= 12).</summary>
    [Test] procedure MissesShareOneLoadOfTheFilesTable;
    /// <summary>CONTROL: the counter line covers all seven files, so a small N is not a skipped loop.</summary>
    [Test] procedure CounterLineCoversAllFiles;
    /// <summary>CONTROL: every file is still linted (the indexed one and the six misses).</summary>
    [Test] procedure EveryFileIsStillLinted;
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
  MAX_SCANS = 3;
  MISS_COUNT = 6;
  SHOWN_CHARS = 300;
  PATTERN = 'membership-scans (\d+) \(files (\d+)\)';

function ScansOf(const pErr: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pErr, PATTERN);
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

procedure TDLV240dbcont24MissScansTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v240dbcont24');
  var Member: string:= TPath.Combine(FDir, 'member');
  var Src: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(Member);
  TDirectory.CreateDirectory(Src);
  var Base: string:= TDLPaths.Repo('tests\lint\raise-in-destructor.pas');
  TFile.Copy(Base, TPath.Combine(Member, 'MemberUnit.pas'), True);
  TFile.Copy(Base, TPath.Combine(Src, 'MemberUnit.pas'), True);
  for var I: Integer:= 1 to MISS_COUNT do
    TFile.Copy(Base, TPath.Combine(Src, Format('MissUnit%d.pas', [I])), True);
  var Db: string:= TPath.Combine(FDir, 'member.sqlite');
  TDLProcess.Run(TT3.Exe, ['index', Member, '--db', Db], FDir);
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', Src, '--db', Db, '--json'], FDir);
    FErr:= R.StdErr;
    FOut:= R.StdOut;
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

procedure TDLV240dbcont24MissScansTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV240dbcont24MissScansTest.MissesShareOneLoadOfTheFilesTable;
begin
  var N: Integer:= ScansOf(FErr);
  Assert.IsTrue(InRange(N, 0, MAX_SCANS), Format('scans=%d: %s', [N, FErr.Substring(0, Min(SHOWN_CHARS, FErr.Length))]));
end;

procedure TDLV240dbcont24MissScansTest.CounterLineCoversAllFiles;
begin
  Assert.IsTrue(TRegEx.IsMatch(FErr, 'membership-scans \d+ \(files ' + IntToStr(MISS_COUNT + 1) + '\)'), FErr);
end;

procedure TDLV240dbcont24MissScansTest.EveryFileIsStillLinted;
begin
  Assert.IsTrue(FErr.Contains('MemberUnit.pas') or FOut.Contains('MemberUnit.pas'), 'MemberUnit missing');
  for var I: Integer:= 1 to MISS_COUNT do
    Assert.IsTrue(FErr.Contains(Format('MissUnit%d.pas', [I])) or FOut.Contains(Format('MissUnit%d.pas', [I])),
      Format('MissUnit%d missing: %s', [I, FOut.Substring(0, Min(SHOWN_CHARS, FOut.Length))]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240dbcont24MissScansTest);

end.