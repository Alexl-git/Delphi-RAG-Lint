unit DLT.Doc1.DocDedupe;

/// <summary>Called from dedupe -- a caller with two call sites is named once (run_doc_dedupe.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_dedupe.ps1 (3 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>Called from dedupe -- a caller with two call sites is named once (run_doc_dedupe.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1DocDedupeTest = class
  strict private
    FWork: string;
    FTarget: string;
    FCalled: string;
    FBak: Boolean;
    FCount: Integer;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>apply: .bak written.</summary>
    [Test] procedure BakWritten;
    /// <summary>Called from: line present.</summary>
    [Test] procedure CalledFromPresent;
    /// <summary>Called from: names CallsTwice exactly once.</summary>
    [Test] procedure CallsTwiceOnce;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  System.RegularExpressions;

procedure TDLDoc1DocDedupeTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docdedupe', ['tests\autodoc\fixtures\doc_dedupe.pas'], Src);
  var Db: string:= FWork + '\dedupe.sqlite';
  FTarget:= Src + '\doc_dedupe.pas';
  TFX.Index(Src, Db, FWork);
  TD1.Spawn(['document', '--qname', 'doc_dedupe.Target', '--db', Db, '--apply'], FWork);
  FBak:= FileExists(FTarget + '.bak');
  FCalled:= TD1.FirstLine(TD1.Get(FTarget), 'Called from:');
  FCount:= TRegEx.Matches(FCalled, 'doc_dedupe\.CallsTwice', [roIgnoreCase]).Count;
end;

procedure TDLDoc1DocDedupeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1DocDedupeTest.BakWritten;
begin
  Assert.IsTrue(FBak, '.bak');
end;

procedure TDLDoc1DocDedupeTest.CalledFromPresent;
begin
  Assert.AreNotEqual('', FCalled, 'Called from line');
end;

procedure TDLDoc1DocDedupeTest.CallsTwiceOnce;
begin
  Assert.AreEqual(1, FCount, FCalled);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1DocDedupeTest);

end.
