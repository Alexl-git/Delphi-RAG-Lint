unit DLT.CR.ChainContinuedBind;

/// <summary>A member call whose receiver chain starts on an EARLIER line never binds as a bare call
/// (v159 RESOLVE): C1..C3 stay unbound, PC1..PC5 are the positive controls.</summary>
/// <remarks>Twin of tests\callresolve\run_chain_continued_bind.ps1 (11 checks -> 11 tests, same
/// expectations; fixtures\chaincont). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_chain_continued_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrChainContinuedBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FLines: TArray<string>;
    function LineOf(const pNeedle: string): Integer;
    function CallTarget(pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes the fixture once and reads the unit source lines.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>every fixture statement is located.</summary>
    [Test] procedure StatementsLocated;
    /// <summary>C1 continued chain .MCall stays unbound.</summary>
    [Test] procedure C1ContinuedChainUnbound;
    /// <summary>C2 continued chain paren-less .MOne stays unbound.</summary>
    [Test] procedure C2ParenlessChainUnbound;
    /// <summary>C3 dot at the end of the line above: unbound.</summary>
    [Test] procedure C3DotAboveUnbound;
    /// <summary>PC1 bare MCall -> uCcG.MCall.</summary>
    [Test] procedure Pc1BareBinds;
    /// <summary>PC2 after a comment ending in a period -> uCcG.MCall.</summary>
    [Test] procedure Pc2AfterCommentBinds;
    /// <summary>PC3 with B do MCall -> uCcP.TBox.MCall.</summary>
    [Test] procedure Pc3WithBinds;
    /// <summary>PC4 short continued chain is not uCcG.MCall.</summary>
    [Test] procedure Pc4ShortChainNotGlobal;
    /// <summary>PC5 after an apostrophe in a brace comment -> uCcG.MCall.</summary>
    [Test] procedure Pc5AfterBraceCommentBinds;
    /// <summary>PC4 the short chain carries its parse-time receiver_text.</summary>
    [Test] procedure Pc4ShortChainHasReceiverText;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.WorkDir;

function TDLCrChainContinuedBindTest.LineOf(const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(FLines) do
    if FLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

function TDLCrChainContinuedBindTest.CallTarget(pLine: Integer; const pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT ifnull(s.qualified_name, '''') AS q, ifnull(e.qualified_name, '''') AS eq FROM refs r ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols e ON e.id = ce.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.start_line = ' + IntToStr(pLine) + ' AND r.name_text = ''' + pName + '''');
  if R.RowCount <> 1 then
    Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'q') + '|' + R.Cell(0, 'eq');
end;

procedure TDLCrChainContinuedBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('chaincont', ['chaincont\System.pas', 'chaincont\uCcG.pas', 'chaincont\uCcP.pas'], Src);
  FDb:= TPath.Combine(FWork, 'chaincont.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
  FLines:= TFile.ReadAllLines(TPath.Combine(Src, 'uCcP.pas'));
end;

procedure TDLCrChainContinuedBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrChainContinuedBindTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrChainContinuedBindTest.StatementsLocated;
begin
  for var N: string in ['.MCall(''chain'')', '.MOne;', 'MCall(''dotabove'')', 'MCall(''bare'')', 'MCall(''aftercomment'')',
    'MCall(''with'')', '.MCall(''short'')', 'MCall(''afterbrace'')'] do
    Assert.IsTrue(LineOf(N) <> -1, 'not located: ' + N);
end;

procedure TDLCrChainContinuedBindTest.C1ContinuedChainUnbound;
begin
  Assert.AreEqual('|', CallTarget(LineOf('.MCall(''chain'')'), 'MCall'), False);
end;

procedure TDLCrChainContinuedBindTest.C2ParenlessChainUnbound;
begin
  Assert.AreEqual('|', CallTarget(LineOf('.MOne;'), 'MOne'), False);
end;

procedure TDLCrChainContinuedBindTest.C3DotAboveUnbound;
begin
  Assert.AreEqual('|', CallTarget(LineOf('MCall(''dotabove'')'), 'MCall'), False);
end;

procedure TDLCrChainContinuedBindTest.Pc1BareBinds;
begin
  Assert.AreEqual('uCcG.MCall|uCcG.MCall', CallTarget(LineOf('MCall(''bare'')'), 'MCall'), False);
end;

procedure TDLCrChainContinuedBindTest.Pc2AfterCommentBinds;
begin
  Assert.AreEqual('uCcG.MCall|uCcG.MCall', CallTarget(LineOf('MCall(''aftercomment'')'), 'MCall'), False);
end;

procedure TDLCrChainContinuedBindTest.Pc3WithBinds;
begin
  Assert.AreEqual('uCcP.TBox.MCall|uCcP.TBox.MCall', CallTarget(LineOf('MCall(''with'')'), 'MCall'), False);
end;

procedure TDLCrChainContinuedBindTest.Pc4ShortChainNotGlobal;
begin
  var V: string:= CallTarget(LineOf('.MCall(''short'')'), 'MCall');
  Assert.IsFalse(V.Contains('uCcG.'), V);
end;

procedure TDLCrChainContinuedBindTest.Pc5AfterBraceCommentBinds;
begin
  Assert.AreEqual('uCcG.MCall|uCcG.MCall', CallTarget(LineOf('MCall(''afterbrace'')'), 'MCall'), False);
end;

procedure TDLCrChainContinuedBindTest.Pc4ShortChainHasReceiverText;
begin
  var N: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COUNT(*) AS n FROM refs WHERE kind = ''call'' AND name_text = ''MCall'' AND start_line = ' +
    IntToStr(LineOf('.MCall(''short'')')) + ' AND receiver_text <> ''''');
  Assert.AreEqual('1', N.Cell(0, 'n'), 'n');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrChainContinuedBindTest);

end.
