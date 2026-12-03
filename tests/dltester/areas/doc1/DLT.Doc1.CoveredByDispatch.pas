unit DLT.Doc1.CoveredByDispatch;

/// <summary>An unprovable Covered by: attribution is marked (unverified), not asserted and not dropped (run_doc_covered_by_dispatch.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_covered_by_dispatch.ps1 (18 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>An unprovable Covered by: attribution is marked (unverified), not asserted and not dropped (run_doc_covered_by_dispatch.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1CoveredByDispatchTest = class
  strict private
    FWork: string;
    FRecv: string;
    FBeta: string;
    FBetaFound: Boolean;
    FAlpha: string;
    FAlphaFound: Boolean;
    FPlain: string;
    FBefore: TArray<string>;
    FAfter: TArray<string>;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Alpha_with recorded an EMPTY receiver.</summary>
    [Test] procedure AlphaWithEmptyReceiver;
    /// <summary>Unknown_with recorded an EMPTY receiver.</summary>
    [Test] procedure UnknownWithEmptyReceiver;
    /// <summary>CONTROL: Beta_direct recorded receiver B (so "empty" is not universal).</summary>
    [Test] procedure BetaDirectHasReceiverB;
    /// <summary>CONTROL: the nested-in-arguments call DID capture its receiver M.</summary>
    [Test] procedure NestedCallCapturedReceiverM;
    /// <summary>TBeta has a Covered by: line at all.</summary>
    [Test] procedure BetaHasCoveredBy;
    /// <summary>the cross-attributed test IS listed (kept, per the ruling -- not dropped).</summary>
    [Test] procedure BetaKeepsUnknownWith;
    /// <summary>and it is MARKED unverified.</summary>
    [Test] procedure BetaMarksUnverified;
    /// <summary>X2: Alpha_with (a with over a typed TAlpha) is NOT on TBeta.</summary>
    [Test] procedure BetaNotAlphaWith;
    /// <summary>CONTROL: the genuine caller Beta_direct is listed.</summary>
    [Test] procedure BetaListsBetaDirect;
    /// <summary>CONTROL: and is NOT marked -- "mark everything" fails here.</summary>
    [Test] procedure BetaDirectNotMarked;
    /// <summary>TAlpha lists Unknown_with.</summary>
    [Test] procedure AlphaListsUnknownWith;
    /// <summary>and marks it unverified -- nothing PROVED it.</summary>
    [Test] procedure AlphaMarksUnknownWith;
    /// <summary>X2: TAlpha lists Alpha_with.</summary>
    [Test] procedure AlphaListsAlphaWith;
    /// <summary>X2: and does NOT mark it -- the resolver proved the with call.</summary>
    [Test] procedure AlphaWithNotMarked;
    /// <summary>PlainHelper is covered by Helper_bare.</summary>
    [Test] procedure PlainHelperCovered;
    /// <summary>and is NOT marked unverified.</summary>
    [Test] procedure PlainHelperNotMarked;
    /// <summary>the Covered by: lines are non-empty (the check is not vacuous).</summary>
    [Test] procedure CoveredLinesNotVacuous;
    /// <summary>and identical after reindex + a second apply.</summary>
    [Test] procedure CoveredLinesIdempotent;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  DLT.Json,
  System.RegularExpressions;

  function CoveredForType(const pLines: TArray<string>; const pType: string; out pFound: Boolean): string;
  begin
    Result:= '';
    pFound:= False;
    var InType: Boolean:= False;
    for var L: string in pLines do
    begin
      if TD1.M(L, '^\s*' + pType + '\s*=\s*(class|interface)') then
        InType:= True
      else if InType and TD1.M(L, '^\s*end;') then
        InType:= False
      else if InType and TD1.M(L, 'Covered by:') then
      begin
        pFound:= True;
        Exit(TRegEx.Replace(TRegEx.Replace(L, '.*Covered by:\s*', ''), '</para>.*', '').Trim);
      end;
    end;
  end;

  function CoveredLines(const pText: string): TArray<string>;
  begin
    Result:= nil;
    for var L: string in TD1.Lines(pText) do
      if TD1.M(L, 'Covered by:') then
        Result:= Result + [L];
  end;

  function Joined(const pValues: TArray<string>): string;
  begin
    Result:= string.Join('|', pValues);
  end;

procedure TDLDoc1CoveredByDispatchTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.StageDir('dispatch', 'tests\autodoc\fixtures\dispatch', Src);
  var Db: string:= FWork + '\dispatch.sqlite';
  var Target: string:= Src + '\dispatch.pas';
  TD1.Idx(Src, Db, FWork);
  var Q: TDLSqlResult:= TFX.Sql(Db, FWork, 'select r.start_line, coalesce(nullif(r.receiver_text,''''),''<EMPTY>'') as recv, s.qualified_name as encl from refs r left join symbols s on s.id=r.enclosing_symbol_id where r.name_text=''TransferFile'' order by r.start_line');
  for var I: Integer:= 0 to Q.RowCount - 1 do
    FRecv:= FRecv + Q.Cell(I, 'recv') + ' ' + Q.Cell(I, 'encl') + #10;
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Target));
  FBeta:= CoveredForType(Lines, 'TBeta', FBetaFound);
  FAlpha:= CoveredForType(Lines, 'TAlpha', FAlphaFound);
  FPlain:= TD1.FirstLine(TD1.Get(Target), 'Covered by:.*Helper_bare');
  FBefore:= CoveredLines(TD1.Get(Target));
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FAfter:= CoveredLines(TD1.Get(Target));
end;

procedure TDLDoc1CoveredByDispatchTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1CoveredByDispatchTest.AlphaWithEmptyReceiver;
begin
  Assert.IsTrue(TD1.M(FRecv, '<EMPTY>\s+dispatchtest\.TDispatchTests\.Alpha_with'), FRecv);
end;

procedure TDLDoc1CoveredByDispatchTest.UnknownWithEmptyReceiver;
begin
  Assert.IsTrue(TD1.M(FRecv, '<EMPTY>\s+dispatchtest\.TDispatchTests\.Unknown_with'), FRecv);
end;

procedure TDLDoc1CoveredByDispatchTest.BetaDirectHasReceiverB;
begin
  Assert.IsTrue(TD1.M(FRecv, '\bB\s+dispatchtest\.TDispatchTests\.Beta_direct'), FRecv);
end;

procedure TDLDoc1CoveredByDispatchTest.NestedCallCapturedReceiverM;
begin
  Assert.IsTrue(TD1.M(FRecv, '\bM\s+dispatchtest\.TDispatchTests\.Alpha_via_interface'), FRecv);
end;

procedure TDLDoc1CoveredByDispatchTest.BetaHasCoveredBy;
begin
  Assert.IsTrue(FBetaFound, 'TBeta Covered by');
end;

procedure TDLDoc1CoveredByDispatchTest.BetaKeepsUnknownWith;
begin
  Assert.IsTrue(TD1.M(FBeta, 'Unknown_with'), FBeta);
end;

procedure TDLDoc1CoveredByDispatchTest.BetaMarksUnverified;
begin
  Assert.IsTrue(TD1.M(FBeta, 'Unknown_with \(unverified\)'), FBeta);
end;

procedure TDLDoc1CoveredByDispatchTest.BetaNotAlphaWith;
begin
  Assert.IsFalse(TD1.M(FBeta, 'Alpha_with'), FBeta);
end;

procedure TDLDoc1CoveredByDispatchTest.BetaListsBetaDirect;
begin
  Assert.IsTrue(TD1.M(FBeta, 'Beta_direct'), FBeta);
end;

procedure TDLDoc1CoveredByDispatchTest.BetaDirectNotMarked;
begin
  Assert.IsFalse(TD1.M(FBeta, 'Beta_direct \(unverified\)'), FBeta);
end;

procedure TDLDoc1CoveredByDispatchTest.AlphaListsUnknownWith;
begin
  Assert.IsTrue(FAlphaFound and TD1.M(FAlpha, 'Unknown_with'), FAlpha);
end;

procedure TDLDoc1CoveredByDispatchTest.AlphaMarksUnknownWith;
begin
  Assert.IsTrue(FAlphaFound and TD1.M(FAlpha, 'Unknown_with \(unverified\)'), FAlpha);
end;

procedure TDLDoc1CoveredByDispatchTest.AlphaListsAlphaWith;
begin
  Assert.IsTrue(FAlphaFound and TD1.M(FAlpha, 'Alpha_with'), FAlpha);
end;

procedure TDLDoc1CoveredByDispatchTest.AlphaWithNotMarked;
begin
  Assert.IsTrue(FAlphaFound and not TD1.M(FAlpha, 'Alpha_with \(unverified\)'), FAlpha);
end;

procedure TDLDoc1CoveredByDispatchTest.PlainHelperCovered;
begin
  Assert.AreNotEqual('', FPlain, 'Helper_bare line');
end;

procedure TDLDoc1CoveredByDispatchTest.PlainHelperNotMarked;
begin
  Assert.IsFalse(TD1.M(FPlain, 'Helper_bare \(unverified\)'), FPlain);
end;

procedure TDLDoc1CoveredByDispatchTest.CoveredLinesNotVacuous;
begin
  Assert.IsTrue(Length(FBefore) >= 3, 'count=' + IntToStr(Length(FBefore)));  // dl:ok magic-literal@8714 -- REVIEWED 2026-12-03 DTEST1b: minimum line count of the old runner check
end;

procedure TDLDoc1CoveredByDispatchTest.CoveredLinesIdempotent;
begin
  Assert.AreEqual(Joined(FBefore), Joined(FAfter), 'Covered by lines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1CoveredByDispatchTest);

end.
