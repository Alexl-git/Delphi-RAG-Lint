unit DLT.Doc2.P3FactsDecay;

/// <summary>Auto-Document phase 3: a facts-only managed block that has gone stale is reported by doc-drift and removed (action=removed, not extended) by `document --apply`.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_factsdecay.ps1 (22 checks -> 22 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_factsdecay.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@c018 -- REVIEWED 2026-12-04 INT-166: DUnitX fixture -- one test per runner check over shared arrange helpers; splitting it would split one twin across classes
  [Category('doc2')]
  TDLD2P3FactsDecayTest = class
  strict private
    FWork: string;
    FWork2: string;
    FTarget: string;
    FIdxRc: Integer;
    FRc1: Integer;
    FRc2: Integer;
    FReRc: Integer;
    FTextIdxRc: Integer;
    FJson1: string;
    FJson2: string;
    FJson3: string;
    FDrift: string;
    FTextFirst: string;
    FTextAfter: string;
    FLinesAfter: TArray<string>;
    FDeclIdx: Integer;
    FMd5Before: string;
    FMd5After: string;
    FT1: string;
    FT2: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>apply #1 exits 0.</summary>
    [Test] procedure Apply1ExitsZero;
    /// <summary>1. apply #1: action=created.</summary>
    [Test] procedure Apply1ActionCreated;
    /// <summary>1. The facts-only remarks block is written (Called from: factsdecay.Caller).</summary>
    [Test] procedure FactsBlockWritten;
    /// <summary>reindex (post-drift) exits 0.</summary>
    [Test] procedure ReindexAfterDriftExitsZero;
    /// <summary>2. doc-drift reports ddFactsBlockStale.</summary>
    [Test] procedure DriftReportsStale;
    /// <summary>2. doc-drift reports fixable=true.</summary>
    [Test] procedure DriftFixable;
    /// <summary>apply #2 exits 0.</summary>
    [Test] procedure Apply2ExitsZero;
    /// <summary>3. apply #2: action=removed (D1: a pure deletion is not a repair).</summary>
    [Test] procedure Apply2ActionRemoved;
    /// <summary>3. apply #2: action is NOT extended (D1: the two are distinguishable).</summary>
    [Test] procedure Apply2NotExtended;
    /// <summary>3. apply #2: edits=1 (a single delete, nothing reinserted).</summary>
    [Test] procedure Apply2EditsOne;
    /// <summary>4. The stale "Called from:" text is gone.</summary>
    [Test] procedure StaleCalledFromGone;
    /// <summary>4. The stale fence markers are gone.</summary>
    [Test] procedure FenceMarkersGone;
    /// <summary>4. The Target declaration is found.</summary>
    [Test] procedure TargetDeclFound;
    /// <summary>4. No /// line directly above Target (the comment is fully removed).</summary>
    [Test] procedure NoDocLineAboveTarget;
    /// <summary>5. apply #3: action=unchanged.</summary>
    [Test] procedure Apply3ActionUnchanged;
    /// <summary>5. apply #3: edits=0.</summary>
    [Test] procedure Apply3EditsZero;
    /// <summary>5. The file is byte-identical after a reindex and apply #3.</summary>
    [Test] procedure ByteIdenticalAfterApply3;
    /// <summary>6. text: index exits 0.</summary>
    [Test] procedure TextIndexExitsZero;
    /// <summary>6. text: apply #1 reports created.</summary>
    [Test] procedure TextApply1Created;
    /// <summary>6. text: apply #2 reports removed, not extended (D1).</summary>
    [Test] procedure TextApply2Removed;
    /// <summary>6. text: apply #2 does NOT say extended (D1).</summary>
    [Test] procedure TextApply2NotExtended;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,  // dl:unit DLT.Doc2.Util accepted
  DLT.WorkDir,
  DLT.Process;

const
  FIXTURE_SRC =
  'unit factsdecay;' + #10 +
  '' + #10 +
  'interface' + #10 +
  '' + #10 +
  'procedure Target;' + #10 +
  '' + #10 +
  'procedure Caller;' + #10 +
  '' + #10 +
  'implementation' + #10 +
  '' + #10 +
  'procedure Target;' + #10 +
  'begin' + #10 +
  'end;' + #10 +
  '' + #10 +
  'procedure Caller;' + #10 +
  'begin' + #10 +
  '  Target;' + #10 +
  'end;' + #10 +
  '' + #10 +
  'end.';
  DRIFT_FROM = 'begin\r\n  Target;\r\nend;';
  DRIFT_TO = 'begin'#13#10'  // no longer calls Target -- the fact above is now stale'#13#10'end;';

procedure TDLD2P3FactsDecayTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2factsdecay');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  FTarget:= TPath.Combine(Src, 'factsdecay.pas');
  TD2.Put(FTarget, FIXTURE_SRC);
  var Db: string:= TPath.Combine(FWork, 'factsdecay.sqlite');
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  var R: TDLProcResult:= TFX.Document(['document', '--qname', 'factsdecay.Target', '--db', Db, '--apply', '--json'], FWork);
  FJson1:= R.StdOut;
  FRc1:= R.ExitCode;
  FTextFirst:= TFile.ReadAllText(FTarget);
  TD2.Edit(FTarget, DRIFT_FROM, DRIFT_TO);
  FReRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FDrift:= TDLEngine.Run(['doc-drift', '--qname', 'factsdecay.Target', '--db', Db, '--json'], FWork).StdOut;
  R:= TFX.Document(['document', '--qname', 'factsdecay.Target', '--db', Db, '--apply', '--json'], FWork);
  FJson2:= R.StdOut;
  FRc2:= R.ExitCode;
  FTextAfter:= TFile.ReadAllText(FTarget);
  FLinesAfter:= TFile.ReadAllLines(FTarget);
  FDeclIdx:= -1;
  for var I: Integer:= 0 to High(FLinesAfter) do
    if TRegEx.IsMatch(FLinesAfter[I], '^procedure Target;') then
    begin
      FDeclIdx:= I;
      Break;
    end;
  FMd5Before:= TD2.Md5(FTarget);
  TFX.Index(Src, Db, FWork);
  FJson3:= TFX.Document(['document', '--qname', 'factsdecay.Target', '--db', Db, '--apply', '--json'], FWork).StdOut;
  FMd5After:= TD2.Md5(FTarget);

  FWork2:= TDLWorkDir.New('d2factsdecaytext');
  var Src2: string:= TPath.Combine(FWork2, 'src');
  TDirectory.CreateDirectory(Src2);
  var Target2: string:= TPath.Combine(Src2, 'factsdecay.pas');
  TD2.Put(Target2, FIXTURE_SRC);
  var Db2: string:= TPath.Combine(FWork2, 'factsdecay.sqlite');
  FTextIdxRc:= TFX.Index(Src2, Db2, FWork2).ExitCode;
  FT1:= TFX.Document(['document', '--qname', 'factsdecay.Target', '--db', Db2, '--apply'], FWork2).StdOut;
  TD2.Edit(Target2, DRIFT_FROM, DRIFT_TO);
  TFX.Index(Src2, Db2, FWork2);
  FT2:= TFX.Document(['document', '--qname', 'factsdecay.Target', '--db', Db2, '--apply'], FWork2).StdOut;
end;

procedure TDLD2P3FactsDecayTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FWork2);
end;

procedure TDLD2P3FactsDecayTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P3FactsDecayTest.Apply1ExitsZero;
begin
  Assert.AreEqual(0, FRc1, 'document exit');
end;

procedure TDLD2P3FactsDecayTest.Apply1ActionCreated;
begin
  Assert.IsTrue(TRegEx.IsMatch(FJson1, '"action":"created"'), FJson1);
end;

procedure TDLD2P3FactsDecayTest.FactsBlockWritten;
begin
  Assert.IsTrue(FTextFirst.Contains(AUTO_BEGIN) and TRegEx.IsMatch(FTextFirst, 'Called from:.*factsdecay\.Caller'), FTextFirst);
end;

procedure TDLD2P3FactsDecayTest.ReindexAfterDriftExitsZero;
begin
  Assert.AreEqual(0, FReRc, 'index exit');
end;

procedure TDLD2P3FactsDecayTest.DriftReportsStale;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDrift, '"kind":"ddFactsBlockStale"'), FDrift);
end;

procedure TDLD2P3FactsDecayTest.DriftFixable;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDrift, '"fixable":true'), FDrift);
end;

procedure TDLD2P3FactsDecayTest.Apply2ExitsZero;
begin
  Assert.AreEqual(0, FRc2, 'document exit');
end;

procedure TDLD2P3FactsDecayTest.Apply2ActionRemoved;
begin
  Assert.IsTrue(TRegEx.IsMatch(FJson2, '"action":"removed"'), FJson2);
end;

procedure TDLD2P3FactsDecayTest.Apply2NotExtended;
begin
  Assert.IsFalse(TRegEx.IsMatch(FJson2, '"action":"extended"'), FJson2);
end;

procedure TDLD2P3FactsDecayTest.Apply2EditsOne;
begin
  Assert.IsTrue(TRegEx.IsMatch(FJson2, '"edits":1'), FJson2);
end;

procedure TDLD2P3FactsDecayTest.StaleCalledFromGone;
begin
  Assert.IsFalse(FTextAfter.Contains('Called from:'), FTextAfter);
end;

procedure TDLD2P3FactsDecayTest.FenceMarkersGone;
begin
  Assert.IsFalse(FTextAfter.Contains('drag-lint:auto'), FTextAfter);
end;

procedure TDLD2P3FactsDecayTest.TargetDeclFound;
begin
  Assert.IsTrue(FDeclIdx >= 0, 'declaration line');
end;

procedure TDLD2P3FactsDecayTest.NoDocLineAboveTarget;
begin
  Assert.IsTrue((FDeclIdx <= 0) or not FLinesAfter[FDeclIdx - 1].TrimLeft.StartsWith('///'), 'a /// line remains above Target');
end;

procedure TDLD2P3FactsDecayTest.Apply3ActionUnchanged;
begin
  Assert.IsTrue(TRegEx.IsMatch(FJson3, '"action":"unchanged"'), FJson3);
end;

procedure TDLD2P3FactsDecayTest.Apply3EditsZero;
begin
  Assert.IsTrue(TRegEx.IsMatch(FJson3, '"edits":0'), FJson3);
end;

procedure TDLD2P3FactsDecayTest.ByteIdenticalAfterApply3;
begin
  Assert.AreEqual(FMd5Before, FMd5After, 'md5 changed');
end;

procedure TDLD2P3FactsDecayTest.TextIndexExitsZero;
begin
  Assert.AreEqual(0, FTextIdxRc, 'index exit');
end;

procedure TDLD2P3FactsDecayTest.TextApply1Created;
begin
  Assert.IsTrue(TRegEx.IsMatch(FT1, 'doc: created -- \d+ edit\(s\) applied'), FT1);
end;

procedure TDLD2P3FactsDecayTest.TextApply2Removed;
begin
  Assert.IsTrue(TRegEx.IsMatch(FT2, 'doc: removed -- 1 edit\(s\) applied'), FT2);
end;

procedure TDLD2P3FactsDecayTest.TextApply2NotExtended;
begin
  Assert.IsFalse(TRegEx.IsMatch(FT2, 'doc: extended'), FT2);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P3FactsDecayTest);

end.
