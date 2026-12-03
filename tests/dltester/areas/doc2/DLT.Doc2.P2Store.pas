unit DLT.Doc2.P2Store;

/// <summary>Auto-Document phase 2 task 1: symbol_facts storage round trip through the hidden doc-facts-selftest verb.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_store.ps1 (8 checks -> 8 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p2_store.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P2StoreTest = class
  strict private
    FWork: string;
    FOut: string;
    FRc: Integer;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>doc-facts-selftest exits 0.</summary>
    [Test] procedure SelftestExitsZero;
    /// <summary>The RT=/CYC= line is present.</summary>
    [Test] procedure RtCycLinePresent;
    /// <summary>ReturnsOwner round-tripped as 'new'.</summary>
    [Test] procedure RtRoundTrip;
    /// <summary>Cyclomatic round-tripped as 14.</summary>
    [Test] procedure CycRoundTrip;
    /// <summary>ReadsFields CSV round-tripped.</summary>
    [Test] procedure ReadsRoundTrip;
    /// <summary>WritesFields CSV round-tripped.</summary>
    [Test] procedure WritesRoundTrip;
    /// <summary>PRESENT=1 for the row just written.</summary>
    [Test] procedure PresentForWrittenRow;
    /// <summary>ABSENT_PRESENT=0 for a symbol id with no symbol_facts row.</summary>
    [Test] procedure AbsentForUnknownId;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir;

procedure TDLD2P2StoreTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2p2store', ['tests\autodoc\fixtures\docp2store\p2store.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'docp2store.sqlite');
  TFX.Index(Src, Db, FWork);
  var R: TDLRunResult:= TDLEngine.Run(['doc-facts-selftest', '--db', Db], FWork);
  FOut:= R.StdOut;
  FRc:= R.ExitCode;
end;

procedure TDLD2P2StoreTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P2StoreTest.SelftestExitsZero;
begin
  Assert.AreEqual(0, FRc, 'exit code');
end;

procedure TDLD2P2StoreTest.RtCycLinePresent;
begin
  Assert.IsTrue(TRegEx.IsMatch(FOut, 'RT=(\S+) CYC=(\S+)'), FOut);
end;

procedure TDLD2P2StoreTest.RtRoundTrip;
begin
  Assert.AreEqual('new', TD2.Grp(FOut, 'RT=(\S+) CYC=(\S+)', 1), FOut);
end;

procedure TDLD2P2StoreTest.CycRoundTrip;
begin
  Assert.AreEqual('14', TD2.Grp(FOut, 'RT=(\S+) CYC=(\S+)', 2), FOut);
end;

procedure TDLD2P2StoreTest.ReadsRoundTrip;
begin
  Assert.AreEqual('FName,FAge', TD2.Grp(FOut, 'READS=(\S+)', 1), FOut);
end;

procedure TDLD2P2StoreTest.WritesRoundTrip;
begin
  Assert.AreEqual('FBalance', TD2.Grp(FOut, 'WRITES=(\S+)', 1), FOut);
end;

procedure TDLD2P2StoreTest.PresentForWrittenRow;
begin
  Assert.AreEqual('1', TD2.Grp(FOut, 'PRESENT=(\d)', 1), FOut);
end;

procedure TDLD2P2StoreTest.AbsentForUnknownId;
begin
  Assert.AreEqual('0', TD2.Grp(FOut, 'ABSENT_PRESENT=(\d)', 1), FOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P2StoreTest);

end.
