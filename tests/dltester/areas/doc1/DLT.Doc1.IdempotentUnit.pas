unit DLT.Doc1.IdempotentUnit;

/// <summary>document --unit --apply is reproducible -- a second pass proposes no edits and leaves the bytes unchanged (run_doc_idempotent_unit.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_idempotent_unit.ps1 (4 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document --unit --apply is reproducible -- a second pass proposes no edits and leaves the bytes unchanged (run_doc_idempotent_unit.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1IdempotentUnitTest = class
  strict private
    FWork: string;
    FEditsA: string;
    FPassBParsed: Boolean;
    FEditsB: string;
    FSame: Boolean;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>passA: produced edits.</summary>
    [Test] procedure PassAProducedEdits;
    /// <summary>passB parsed.</summary>
    [Test] procedure PassBParsed;
    /// <summary>GATE passB: edits = 0 (reproducible).</summary>
    [Test] procedure PassBNoEdits;
    /// <summary>IDEMPOTENT: bytes identical after pass B vs pass A.</summary>
    [Test] procedure BytesIdentical;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX;

procedure TDLDoc1IdempotentUnitTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docidemunit', ['tests\autodoc\fixtures\doc_idem_unit.pas'], Src);
  var Target: string:= Src + '\doc_idem_unit.pas';
  var Db: string:= FWork + '\idemunit.sqlite';
  TFX.Index(Src, Db, FWork);
  FEditsA:= TD1.JField(TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply', '--json'], FWork).StdOut, 'edits');
  var BytesA: string:= TD1.Md5(Target);
  TFX.Index(Src, Db, FWork);
  var B: string:= TD1.Spawn(['document', '--unit', Target, '--db', Db, '--json'], FWork).StdOut;
  FEditsB:= TD1.JField(B, 'edits');
  FPassBParsed:= FEditsB <> '';
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FSame:= BytesA = TD1.Md5(Target);
end;

procedure TDLDoc1IdempotentUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1IdempotentUnitTest.PassAProducedEdits;
begin
  Assert.IsTrue(StrToIntDef(FEditsA, 0) > 0, 'edits=' + FEditsA);
end;

procedure TDLDoc1IdempotentUnitTest.PassBParsed;
begin
  Assert.IsTrue(FPassBParsed, 'passB json');
end;

procedure TDLDoc1IdempotentUnitTest.PassBNoEdits;
begin
  Assert.IsTrue(FPassBParsed and (StrToIntDef(FEditsB, -1) = 0), 'edits=' + FEditsB);
end;

procedure TDLDoc1IdempotentUnitTest.BytesIdentical;
begin
  Assert.IsTrue(FSame, 'bytes differ after pass B');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1IdempotentUnitTest);

end.
