unit DLT.Doc1.Idempotent;

/// <summary>document --qname --apply is idempotent -- run 2 reports unchanged, 0 edits, not applied (run_doc_idempotent.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_idempotent.ps1 (6 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document --qname --apply is idempotent -- run 2 reports unchanged, 0 edits, not applied (run_doc_idempotent.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1IdempotentTest = class
  strict private
    FWork: string;
    F1: TArray<string>;
    F2: TArray<string>;
    FSame: Boolean;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>run1: action = created.</summary>
    [Test] procedure Run1Created;
    /// <summary>run1: applied = true.</summary>
    [Test] procedure Run1Applied;
    /// <summary>run2: action = unchanged.</summary>
    [Test] procedure Run2Unchanged;
    /// <summary>run2: edits = 0.</summary>
    [Test] procedure Run2NoEdits;
    /// <summary>run2: applied = false.</summary>
    [Test] procedure Run2NotApplied;
    /// <summary>IDEMPOTENT: file bytes identical after run 2 vs run 1.</summary>
    [Test] procedure BytesIdentical;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX;

procedure TDLDoc1IdempotentTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docidem', ['tests\autodoc\fixtures\doc_generate.pas'], Src);
  var Target: string:= Src + '\doc_generate.pas';
  var Db: string:= FWork + '\idem.sqlite';
  TFX.Index(Src, Db, FWork);
  var R1: string:= TD1.Spawn(['document', '--qname', 'doc_generate.Add', '--db', Db, '--apply', '--json'], FWork).StdOut;
  F1:= [TD1.JField(R1, 'action'), TD1.JField(R1, 'applied')];
  var Bytes1: string:= TD1.Md5(Target);
  TFX.Index(Src, Db, FWork);
  var R2: string:= TD1.Spawn(['document', '--qname', 'doc_generate.Add', '--db', Db, '--apply', '--json'], FWork).StdOut;
  F2:= [TD1.JField(R2, 'action'), TD1.JField(R2, 'edits'), TD1.JField(R2, 'applied')];
  FSame:= Bytes1 = TD1.Md5(Target);
end;

procedure TDLDoc1IdempotentTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1IdempotentTest.Run1Created;
begin
  Assert.AreEqual('created', F1[0], 'action');
end;

procedure TDLDoc1IdempotentTest.Run1Applied;
begin
  Assert.AreEqual('true', F1[1], 'applied');
end;

procedure TDLDoc1IdempotentTest.Run2Unchanged;
begin
  Assert.AreEqual('unchanged', F2[0], 'action');
end;

procedure TDLDoc1IdempotentTest.Run2NoEdits;
begin
  Assert.AreEqual('0', F2[1], 'edits');
end;

procedure TDLDoc1IdempotentTest.Run2NotApplied;
begin
  Assert.AreEqual('false', F2[2], 'applied');
end;

procedure TDLDoc1IdempotentTest.BytesIdentical;
begin
  Assert.IsTrue(FSame, 'bytes differ after run 2');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1IdempotentTest);

end.
