unit DLT.Doc1.CalledFromTypeFilter;

/// <summary>The Called from: name bucket drops a candidate whose receiver type is a provably foreign project type (run_called_from_type_filter.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_called_from_type_filter.ps1 (6 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>The Called from: name bucket drops a candidate whose receiver type is a provably foreign project type (run_called_from_type_filter.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1CalledFromTypeFilterTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FLines: TArray<string>;
    FCf: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exit 0.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>exactly one Called from: line naming RealMine.</summary>
    [Test] procedure CalledFromLineExists;
    /// <summary>REAL: RealMine listed.</summary>
    [Test] procedure RealMineListed;
    /// <summary>REAL: RealKid (descendant receiver) listed.</summary>
    [Test] procedure RealKidListed;
    /// <summary>CONTROL: LibTyped (library type) KEPT, marked ?.</summary>
    [Test] procedure LibTypedKeptMarked;
    /// <summary>FABRICATED: ForeignTyped (foreign project type) DROPPED.</summary>
    [Test] procedure ForeignTypedDropped;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir;

procedure TDLDoc1CalledFromTypeFilterTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.StageDir('cftype', 'tests\autodoc\fixtures\called_from_type', Src);
  var Db: string:= FWork + '\cf.sqlite';
  FIdxRc:= TD1.Idx(Src, Db, FWork);
  var Doc: string:= TD1.Spawn(['document', '--unit', Src + '\ctf.pas', '--db', Db], FWork).StdOut;
  for var L: string in TD1.Lines(Doc) do
    if TD1.M(L, 'Called from:') and TD1.M(L, 'RealMine') then
      FLines:= FLines + [L];
  if Length(FLines) >= 1 then
    FCf:= FLines[0];
end;

procedure TDLDoc1CalledFromTypeFilterTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1CalledFromTypeFilterTest.IndexBuilt;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1CalledFromTypeFilterTest.CalledFromLineExists;
begin
  Assert.AreEqual(1, Integer(Length(FLines)), 'lines naming RealMine');
end;

procedure TDLDoc1CalledFromTypeFilterTest.RealMineListed;
begin
  Assert.IsTrue(TD1.M(FCf, 'ctf\.RealMine'), FCf);
end;

procedure TDLDoc1CalledFromTypeFilterTest.RealKidListed;
begin
  Assert.IsTrue(TD1.M(FCf, 'ctf\.RealKid'), FCf);
end;

procedure TDLDoc1CalledFromTypeFilterTest.LibTypedKeptMarked;
begin
  Assert.IsTrue(TD1.M(FCf, 'ctf\.LibTyped \(ctf\.pas\) \?'), FCf);
end;

procedure TDLDoc1CalledFromTypeFilterTest.ForeignTypedDropped;
begin
  Assert.IsFalse(TD1.M(FCf, 'ForeignTyped'), FCf);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1CalledFromTypeFilterTest);

end.
