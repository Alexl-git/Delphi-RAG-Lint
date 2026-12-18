unit DLT.Doc1.Fixpoint;

/// <summary>`document` is a fixed point after ONE pass: apply, reindex, and the second pass proposes 0 edits
/// (1.70 SMALLROWS, INBOX-orm3-server-153 round-1 bug 3: doc-drift 93 -> 2,583 after one autodoc round).</summary>
/// <remarks>Two sets. The fixture set (tests\autodoc\fixtures\fixpoint) holds the two shapes that took a
/// second pass on ORM3 COMMON: an AUTO_SUM summary the harvest now demotes to remarks (FixpointDemoted), and a
/// block that takes part in reconciliation only once written (FixpointHidden). The real set is a copy of
/// src\analysis. Before the fix the fixture set's pass 2 proposed 2 edits per shape and ORM3 COMMON 4 edits on
/// 2 declarations. 1.70.1 DOCFIX adds FixpointExternal (ORM3 COMMON uPipesBase): a signature-less `external`
/// completion clause is neither an overload of its own declaration nor a function without a <returns>.
/// Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>`document` twice: the second pass proposes no edits, on fixtures and on a real unit set.</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1FixpointTest = class
  strict private
    FWorkFx: string;
    FWorkReal: string;
    FFxEditsA: string;
    FFxEditsB: string;
    FFxSame: Boolean;
    FDemoted: string;
    FHidden: string;
    FExternal: string;
    FNoReturnsDrift: Integer;
    FRealEditsA: string;
    FRealEditsB: string;
  public
    /// <summary>Stages both sets and runs apply / reindex / dry-run on each; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Fixture set, pass 1 wrote edits (the run did something).</summary>
    [Test] procedure FixturePassAProducedEdits;
    /// <summary>GATE fixture set, pass 2: edits = 0.</summary>
    [Test] procedure FixturePassBNoEdits;
    /// <summary>Fixture set: bytes identical after applying pass 2.</summary>
    [Test] procedure FixtureBytesIdentical;
    /// <summary>Positive control: pass 1 already moved the demoted prose into remarks and dropped the stale
    /// AUTO_SUM summary.</summary>
    [Test] procedure DemotedProseWrittenOnPassA;
    /// <summary>Positive control: pass 1 already wrote the whole, tagged Called-from list (no window).</summary>
    [Test] procedure HiddenCallerListWholeOnPassA;
    /// <summary>DOCFIX: the completion clause `function InitAcl; external ...` is not numbered as an overload of
    /// its declaration; the real external overload pair AddAce keeps its 1 of 2 / 2 of 2 (positive control).</summary>
    [Test] procedure ExternalClauseNotAnOverload;
    /// <summary>DOCFIX: after pass 1, doc-drift reports no "returns a value but has no <returns> tag" on the
    /// set (the writer does not write one on a completion clause, and the checker agrees).</summary>
    [Test] procedure ExternalClauseNoReturnsDrift;
    /// <summary>Real set, pass 1 wrote edits.</summary>
    [Test] procedure RealPassAProducedEdits;
    /// <summary>GATE real set (copy of src\analysis), pass 2: edits = 0.</summary>
    [Test] procedure RealPassBNoEdits;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir;

{ Apply, reindex, dry-run: the pass-1 and pass-2 edit counts. }
procedure TwoPasses(const pSrc, pDb, pWork: string; out pEditsA, pEditsB: string);
begin
  TD1.Idx(pSrc, pDb, pWork);
  pEditsA:= TD1.JField(TD1.Spawn(['document-all', '--db', pDb, '--apply', '--no-backup', '--json'], pWork).StdOut, 'edits');
  TD1.Idx(pSrc, pDb, pWork);
  pEditsB:= TD1.JField(TD1.Spawn(['document-all', '--db', pDb, '--json'], pWork).StdOut, 'edits');
end;

procedure TDLDoc1FixpointTest.SetupFixture;
begin
  var Src: string;
  FWorkFx:= TD1.StageDir('docfixpoint', 'tests\autodoc\fixtures\fixpoint', Src);
  var Db: string:= FWorkFx + '\fixpoint.sqlite';
  TwoPasses(Src, Db, FWorkFx, FFxEditsA, FFxEditsB);
  FDemoted:= TD1.Get(Src + '\FixpointDemoted.pas');
  FHidden := TD1.Get(Src + '\FixpointHidden.pas');
  FExternal:= TD1.Get(Src + '\FixpointExternal.pas');
  for var R: TD1Finding in TD1.Findings(Db, FWorkFx) do
    if (R.Rule = 'doc-drift') and R.Message.Contains('has no <returns> tag') then
      Inc(FNoReturnsDrift);
  var BytesA: string:= TD1.Md5(Src + '\FixpointDemoted.pas') + TD1.Md5(Src + '\FixpointHidden.pas');
  TD1.Spawn(['document-all', '--db', Db, '--apply', '--no-backup'], FWorkFx);
  FFxSame:= BytesA = TD1.Md5(Src + '\FixpointDemoted.pas') + TD1.Md5(Src + '\FixpointHidden.pas');

  var RealSrc: string;
  FWorkReal:= TD1.StageDir('docfixpointreal', 'src\analysis', RealSrc);
  TwoPasses(RealSrc, FWorkReal + '\real.sqlite', FWorkReal, FRealEditsA, FRealEditsB);
end;

procedure TDLDoc1FixpointTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWorkFx);
  TDLWorkDir.Drop(FWorkReal);
end;

procedure TDLDoc1FixpointTest.FixturePassAProducedEdits;
begin
  Assert.IsTrue(StrToIntDef(FFxEditsA, 0) > 0, 'edits=' + FFxEditsA);
end;

procedure TDLDoc1FixpointTest.FixturePassBNoEdits;
begin
  Assert.AreEqual('0', FFxEditsB, 'pass 2 edits');
end;

procedure TDLDoc1FixpointTest.FixtureBytesIdentical;
begin
  Assert.IsTrue(FFxSame, 'bytes differ after pass 2');
end;

procedure TDLDoc1FixpointTest.DemotedProseWrittenOnPassA;
begin
  Assert.IsTrue(TD1.M(FDemoted, '<!-- drag-lint:auto -->Compatibility alias'), 'demoted prose in remarks: ' + FDemoted);
  Assert.IsFalse(FDemoted.Contains('<!-- drag-lint:auto sum -->'), 'stale AUTO_SUM summary kept: ' + FDemoted);
end;

procedure TDLDoc1FixpointTest.HiddenCallerListWholeOnPassA;
begin
  Assert.IsTrue(FHidden.Contains('FixpointHidden.C6 (FixpointHidden.pas)'), 'C6 listed: ' + FHidden);
  Assert.IsFalse(FHidden.Contains('more)'), 'capped window written: ' + FHidden);
end;

{ Occurrences of pNeedle in pText. }
function CountOf(const pText, pNeedle: string): Integer;
begin
  Result:= 0;
  var P: Integer:= pText.IndexOf(pNeedle);
  while P >= 0 do
  begin
    Inc(Result);
    P:= pText.IndexOf(pNeedle, P + pNeedle.Length);
  end;
end;

procedure TDLDoc1FixpointTest.ExternalClauseNotAnOverload;
begin
  Assert.AreEqual(1, CountOf(FExternal, 'Overload 1 of 2'), 'Overload 1 of 2 (AddAce only): ' + FExternal);
  Assert.AreEqual(1, CountOf(FExternal, 'Overload 2 of 2'), 'Overload 2 of 2 (AddAce only): ' + FExternal);
end;

procedure TDLDoc1FixpointTest.ExternalClauseNoReturnsDrift;
begin
  Assert.AreEqual(0, FNoReturnsDrift, 'doc-drift no-<returns> findings on the fixture set');
end;

procedure TDLDoc1FixpointTest.RealPassAProducedEdits;
begin
  Assert.IsTrue(StrToIntDef(FRealEditsA, 0) > 0, 'edits=' + FRealEditsA);
end;

procedure TDLDoc1FixpointTest.RealPassBNoEdits;
begin
  Assert.AreEqual('0', FRealEditsB, 'pass 2 edits');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1FixpointTest);

end.
