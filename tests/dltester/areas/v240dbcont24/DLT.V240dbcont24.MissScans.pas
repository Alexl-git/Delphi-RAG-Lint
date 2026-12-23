unit DLT.V240dbcont24.MissScans;

/// <summary>2.4 DBCONT24: TDbMembershipProbe answers a MISS (a file the index does not hold) from one load of the files
/// table per DB. Before, every miss ran a case-insensitive scan and a file-name LIKE scan of the whole table, which on a
/// library index (many thousand rows) dominated `lint &lt;dir&gt;` over files that sit in a later candidate DB.</summary>
/// <remarks>Counter: MembershipScanCount (scans the files table paid; a probe load counts 1). Fixture: one tests\lint file
/// indexed into a scratch DB; six other tests\lint files (which exist on disk, so the 8.3 retry runs) are the misses.
/// On 2.3 the six misses cost 12 scans. Category v240dbcont24.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Membership probe miss scans (DBCONT24).</summary>
  [TestFixture]
  [Category('v240dbcont24')]
  TDLV240dbcont24MissScansTest = class
  strict private
    FDir: string;
    FDb: string;
    function Miss(pIndex: Integer): string;
  public
    /// <summary>Stages the one-file index.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>RED on 2.3: six misses cost twelve scans; one load is one scan.</summary>
    [Test] procedure MissesShareOneLoadOfTheFilesTable;
    /// <summary>CONTROL: the probe's answers equal the one-shot DbMembership for a member, a case-variant member, existing and
    /// absent non-members.</summary>
    [Test] procedure ProbeAnswersEqualOneShot;
    /// <summary>CONTROL: the member is still found (byte-exact SQL) and is not counted as a scan.</summary>
    [Test] procedure MemberIsFoundWithoutAScan;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T3s1.Common,
  DRagLint.Storage.FileMembership;

const
  MEMBER = 'raise-in-destructor';
  MISSES: array[0..5] of string = ('try-except-swallowed', 'weak-hash-for-secret', 'assert-call', 'bare-except', 'approx-constant', 'bad-bit-mask');

function TDLV240dbcont24MissScansTest.Miss(pIndex: Integer): string;
begin
  Result:= TDLPaths.Repo('tests\lint\' + MISSES[pIndex] + '.pas');
end;

procedure TDLV240dbcont24MissScansTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v240dbcont24');
  var Src: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(Src);
  TFile.Copy(TDLPaths.Repo('tests\lint\' + MEMBER + '.pas'), TPath.Combine(Src, MEMBER + '.pas'), True);
  FDb:= TPath.Combine(FDir, 'member.sqlite');
  TDLProcess.Run(TT3.Exe, ['index', Src, '--db', FDb], FDir);
end;

procedure TDLV240dbcont24MissScansTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV240dbcont24MissScansTest.MissesShareOneLoadOfTheFilesTable;
begin
  var Probe: TDbMembershipProbe:= TDbMembershipProbe.Create(FDb);
  try
    var Before: Integer:= MembershipScanCount;
    for var I: Integer:= Low(MISSES) to High(MISSES) do
      Assert.IsFalse(Probe.Contains(Miss(I)), MISSES[I] + ' is not in the index');
    Assert.AreEqual(1, MembershipScanCount - Before, 'six misses, one load of the files table');
  finally
    Probe.Free;
  end;
end;

procedure TDLV240dbcont24MissScansTest.ProbeAnswersEqualOneShot;
begin
  var Asked: TArray<string>:= [
    TPath.Combine(TPath.Combine(FDir, 'src'), MEMBER + '.pas'),
    UpperCase(TPath.Combine(TPath.Combine(FDir, 'src'), MEMBER + '.pas')),
    TPath.Combine(TPath.Combine(FDir, 'src'), 'no-such-file.pas'),
    Miss(0), Miss(3)];
  var Probe: TDbMembershipProbe:= TDbMembershipProbe.Create(FDb);
  try
    for var P: string in Asked do
    begin
      var R1, R2: string;
      Assert.AreEqual(Ord(DbMembership(FDb, P, R1)), Ord(Probe.Membership(P, R2)), P);
    end;
  finally
    Probe.Free;
  end;
end;

procedure TDLV240dbcont24MissScansTest.MemberIsFoundWithoutAScan;
begin
  var Probe: TDbMembershipProbe:= TDbMembershipProbe.Create(FDb);
  try
    var Before: Integer:= MembershipScanCount;
    Assert.IsTrue(Probe.Contains(TPath.Combine(TPath.Combine(FDir, 'src'), MEMBER + '.pas')), 'member');
    Assert.AreEqual(0, MembershipScanCount - Before, 'a byte-exact hit never scans');
  finally
    Probe.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240dbcont24MissScansTest);

end.