unit DLT.V230sha2x23.SharedHash;

/// <summary>2.3 SHA2X23: a call-site file is SHA-256'd once per index run, not once per resolver.</summary>
/// <remarks>New test (no PowerShell runner). Category v230sha2x23. The library-scale proof (one-file update,
/// index_db_diff IDENTICAL, paired timing) is in the lane notes, not here.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The shared source-hash memo (DRagLint.Core.FileTime.SourceSha256) and its use by the resolvers.</summary>
  [TestFixture]
  [Category('v230sha2x23')]
  TDLV230Sha2x23Test = class
  strict private
    FDir: string;
  public
    /// <summary>A fresh work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>S1: an index of a unit with call sites hashes each probed file once: the calls pass probes it and
    /// the dispatch / indirect probes reuse that hash (reused count above 0, hashed count not above the file count).</summary>
    [Test] procedure S1_IndexHashesEachFileOnce;
    /// <summary>S2: the memo answers the same hash as THashSHA2 for the same text, reuses it for the same path and
    /// stamp, re-hashes for another stamp or size, forgets on SourceShaClear, and never memoises an invalid stamp.</summary>
    [Test] procedure S2_MemoKeyedByPathAndStamp;
  end;

implementation

uses
  System.Hash,
  System.IOUtils,
  System.SysUtils,
  DRagLint.Core.FileTime,
  DLT.WorkDir,
  DLT.Engine;

const
  SH_UNIT = 'unit uSh;'#13#10'interface'#13#10'type'#13#10'  TBase = class'#13#10 +
    '    procedure Run(A: Integer); virtual;'#13#10'  end;'#13#10'  TBaseClass = class of TBase;'#13#10 +
    '  TNotify = procedure of object;'#13#10'  TKid = class(TBase)'#13#10 +
    '    FOn: TNotify;'#13#10'    procedure Run(A: Integer); override;'#13#10'    procedure Hook;'#13#10 +
    '    procedure Wire;'#13#10'  end;'#13#10'procedure Make(C: TBaseClass);'#13#10'procedure Use(K: TKid);'#13#10 +
    'implementation'#13#10'procedure TBase.Run(A: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TKid.Run(A: Integer);'#13#10'begin'#13#10'  inherited;'#13#10'end;'#13#10 +
    'procedure TKid.Hook;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TKid.Wire;'#13#10'begin'#13#10'  FOn:= Hook;'#13#10'end;'#13#10 +
    'procedure Make(C: TBaseClass);'#13#10'begin'#13#10'  C.Create;'#13#10'end;'#13#10 +
    'procedure Use(K: TKid);'#13#10'begin'#13#10'  K.Run(1);'#13#10'  Make(TKid);'#13#10'end;'#13#10'end.'#13#10;
procedure TDLV230Sha2x23Test.Setup;
begin
  FDir:= TDLWorkDir.New('v230sha2x23');
end;

procedure TDLV230Sha2x23Test.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV230Sha2x23Test.S1_IndexHashesEachFileOnce;
begin
  var Src: string:= TPath.Combine(FDir, 'sh');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'uSh.pas'), SH_UNIT, TEncoding.ANSI);
  var Hashed0, Reused0, Hashed, Reused: Int64;
  SourceShaCounts(Hashed0, Reused0);
  { INT23E: in process on purpose -- SourceShaCounts reads this process's counters, so a spawned engine
    (the full battery's exe mode) left them at 0 and failed the positive control. }
  var Res: TDLRunResult:= TDLEngine.RunInProc(['index', Src, '--db', TPath.Combine(FDir, 'sh.sqlite'), '--library-db', 'none'], FDir);
  Assert.AreEqual(0, Res.ExitCode, 'index exits 0');
  SourceShaCounts(Hashed, Reused);
  Assert.IsTrue(Hashed - Hashed0 >= 1, 'positive control: the resolvers probed the file (hashed at least once)');
  Assert.IsTrue(Hashed - Hashed0 <= 1, 'one file, hashed once across calls / dispatch / indirect');
  Assert.IsTrue(Reused - Reused0 >= 1, 'a later resolver reused the hash');
end;

procedure TDLV230Sha2x23Test.S2_MemoKeyedByPathAndStamp;
var
  Hashed0, Reused0, Hashed, Reused: Int64;
  St, Other: TSourceStamp;
begin
  SourceShaClear;
  var P: string:= TPath.Combine(FDir, 'm.pas');
  TFile.WriteAllText(P, 'abc', TEncoding.ANSI);
  St:= SourceStampOf(P);
  Assert.IsTrue(St.Valid, 'a file that exists has a valid stamp');
  Assert.IsFalse(SourceStampOf(P + '.none').Valid, 'a missing file has no stamp');
  SourceShaCounts(Hashed0, Reused0);
  Assert.AreEqual(THashSHA2.GetHashString('abc'), SourceSha256(P, St, 'abc'), 'same digest as THashSHA2');
  Assert.AreEqual(THashSHA2.GetHashString('abc'), SourceSha256(UpperCase(P), St, 'abc'), 'path key ignores case');
  SourceShaCounts(Hashed, Reused);
  Assert.AreEqual(Int64(1), Hashed - Hashed0, 'hashed once');
  Assert.AreEqual(Int64(1), Reused - Reused0, 'second ask reused');
  Other:= St;
  Other.Written:= St.Written + 1;
  Assert.AreEqual(THashSHA2.GetHashString('abd'), SourceSha256(P, Other, 'abd'), 'another write time re-hashes');
  Other:= St;
  Other.Size:= St.Size + 1;
  Assert.AreEqual(THashSHA2.GetHashString('abe'), SourceSha256(P, Other, 'abe'), 'another size re-hashes');
  SourceShaClear;
  SourceShaCounts(Hashed0, Reused0);
  SourceSha256(P, St, 'abc');
  SourceShaCounts(Hashed, Reused);
  Assert.AreEqual(Int64(1), Hashed - Hashed0, 'cleared: hashed again');
  Other:= Default(TSourceStamp);
  SourceShaCounts(Hashed0, Reused0);
  SourceSha256(P, Other, 'abc');
  SourceSha256(P, Other, 'abc');
  SourceShaCounts(Hashed, Reused);
  Assert.AreEqual(Int64(2), Hashed - Hashed0, 'an invalid stamp is never memoised: hashed both times');
  Assert.AreEqual(Int64(0), Reused - Reused0, 'an invalid stamp is never reused');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230Sha2x23Test);

end.