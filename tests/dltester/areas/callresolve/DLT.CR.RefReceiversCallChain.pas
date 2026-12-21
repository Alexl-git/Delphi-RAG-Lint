unit DLT.CR.RefReceiversCallChain;

/// <summary>ref_receivers links the LAST selector of a call chain to the ref that is its receiver:
/// `A.GetB(1).Count` -> GetB, `MakeA().GetB(2).Count` -> GetB, `A.GetB(Twice(3)).Count` -> GetB (nested
/// parens); controls: a bare head (`MakeB().Count` -> MakeB) and a plain dotted call (`A.GetB(4)` -> A).</summary>
/// <remarks>Twin of tests\callresolve\run_ref_receivers_call_chain.ps1 (6 checks -> 6 tests, same
/// expectations). The embedded fixture was extracted verbatim to tests\callresolve\fixtures\refrcv-chain.
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_ref_receivers_call_chain.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrRefReceiversCallChainTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    FDbBuilt: Boolean;
    function ReceiverNames(const pMarker, pName: string): TArray<string>;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>The ref at the marker has a ref_receivers row naming the expected receiver ref.</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Ref name at that line.</param>
    /// <param name="pReceiver">Expected receiver ref name.</param>
    [Test]
    [TestCase('C1 A.GetB(1).Count -> receiver ref GetB', 'C1,Count,GetB')]
    [TestCase('C2 MakeA().GetB(2).Count -> receiver ref GetB', 'C2,Count,GetB')]
    [TestCase('C3 A.GetB(Twice(3)).Count -> receiver ref GetB (nested parens)', 'C3,Count,GetB')]
    [TestCase('B1 CONTROL MakeB().Count -> receiver ref MakeB (bare head)', 'B1,Count,MakeB')]
    [TestCase('N1 CONTROL A.GetB(4) -> receiver ref A (plain dotted)', 'N1,GetB,A')]
    procedure HasReceiverRef(const pMarker, pName, pReceiver: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrRefReceiversCallChainTest.ReceiverNames(const pMarker, pName: string): TArray<string>;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FSrc, 'uUse.pas'));
  var Ln: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '// ' + TRegEx.Escape(pMarker) + '$') then
    begin
      Ln:= I + 1;
      Break;
    end;
  Assert.IsTrue(Ln > 0, 'no marker ' + pMarker);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.receiver_text AS rt, v.name_text AS vn, v.start_col AS vc FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN ref_receivers rr ON rr.ref_id = r.id LEFT JOIN refs v ON v.id = rr.receiver_ref_id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Ln) + ' AND f.path LIKE ''%\uUse.pas'' ' +
    'AND r.kind IN (''call'',''member-access'',''read'',''write'') ORDER BY r.kind');
  Result:= [];
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [R.Cell(I, 'vn')];
end;

procedure TDLCrRefReceiversCallChainTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('refrcvchain');
  FSrc:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(FSrc);
  for var F: string in TDirectory.GetFiles(TCR.Fixture('refrcv-chain')) do
    TDLWorkDir.CopyInto(F, FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FSrc, 'App.dpr'), '--db', FDb], FWork);
  FDbBuilt:= TFile.Exists(FDb);
end;

procedure TDLCrRefReceiversCallChainTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrRefReceiversCallChainTest.IndexBuilt;
begin
  Assert.IsTrue(FDbBuilt, FDb);
end;

procedure TDLCrRefReceiversCallChainTest.HasReceiverRef(const pMarker, pName, pReceiver: string);
begin
  var Names: TArray<string>:= ReceiverNames(pMarker, pName);
  var Found: Boolean:= False;
  for var N: string in Names do
    if N = pReceiver then
      Found:= True;
  Assert.IsTrue((Length(Names) >= 1) and Found, pMarker + ' receiver refs: ' + string.Join(',', Names));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrRefReceiversCallChainTest);

end.
