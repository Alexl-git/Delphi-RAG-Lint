unit DLT.D2b1.DerefCallReceiverRefs;

/// <summary>A member access through a dereferenced call receiver (F()^.M, G(1, 2)^.N, PRec(P)^.K) emits
/// exactly one member-access ref, like the positive control F().L, with the deref kept in the
/// receiver text.</summary>
/// <remarks>Twin of tests\autotest\run_deref_call_receiver_refs.ps1 (7 checks -> 7 tests, same
/// expectations; the fixture text is areas\d2b1\fixtures\uDerefCall.pas.txt). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_deref_call_receiver_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDerefCallTest = class
  strict private
    FWork: string;
    FIndexCode: Integer;
    FRows: TDLSqlResult;
    function Count(const pName, pKind: string; pLine: Integer): Integer;
  public
    /// <summary>Indexes the fixture and reads the refs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Positive control F().L (G6) has one row.</summary>
    [Test] procedure ControlCallReceiver;
    /// <summary>F()^.M emits one member-access.</summary>
    [Test] procedure DerefOfCallM;
    /// <summary>G(1, 2)^.N emits one member-access.</summary>
    [Test] procedure DerefOfCallWithArgsN;
    /// <summary>PRec(P)^.K emits one member-access (G5 rung).</summary>
    [Test] procedure DerefOfCastK;
    /// <summary>No duplicate rows (4 total).</summary>
    [Test] procedure FourRowsTotal;
    /// <summary>The receiver text keeps the deref.</summary>
    [Test] procedure ReceiverTextKeepsDeref;
  end;

implementation

uses
  System.SysUtils,
  DLT.D2b1.Common,
  DLT.FX,
  DLT.WorkDir;

function TDLD2bDerefCallTest.Count(const pName, pKind: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if (FRows.Cell(I, 'name_text') = pName) and ((pKind = '') or (FRows.Cell(I, 'kind') = pKind))
      and (FRows.Cell(I, 'start_line') = IntToStr(pLine)) then
      Inc(Result);
end;

procedure TDLD2bDerefCallTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('derefcall', ['uDerefCall.pas.txt'], Src);
  var Db: string:= FWork + '\deref.sqlite';
  FIndexCode:= TFX.Index(Src, Db, FWork).ExitCode;
  FRows:= TFX.Sql(Db, FWork, 'select name_text, kind, start_line, receiver_text from refs ' +
    'where name_text in (''M'',''N'',''K'',''L'') order by start_line, start_col');
end;

procedure TDLD2bDerefCallTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDerefCallTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLD2bDerefCallTest.ControlCallReceiver;
begin
  Assert.AreEqual(1, Count('L', '', 40), 'rows for L at line 40');  // dl:ok large-magic-number@06e4 -- REVIEWED 2026-12-03 DTEST2b: fixture source line number the runner asserts on
end;

procedure TDLD2bDerefCallTest.DerefOfCallM;
begin
  Assert.AreEqual(1, Count('M', 'member-access', 37), 'member-access rows for M at line 37');  // dl:ok large-magic-number@6401 -- REVIEWED 2026-12-03 DTEST2b: fixture source line number the runner asserts on
end;

procedure TDLD2bDerefCallTest.DerefOfCallWithArgsN;
begin
  Assert.AreEqual(1, Count('N', 'member-access', 38), 'member-access rows for N at line 38');  // dl:ok large-magic-number@6794 -- REVIEWED 2026-12-03 DTEST2b: fixture source line number the runner asserts on
end;

procedure TDLD2bDerefCallTest.DerefOfCastK;
begin
  Assert.AreEqual(1, Count('K', 'member-access', 39), 'member-access rows for K at line 39');  // dl:ok large-magic-number@e768 -- REVIEWED 2026-12-03 DTEST2b: fixture source line number the runner asserts on
end;

procedure TDLD2bDerefCallTest.FourRowsTotal;
begin
  Assert.AreEqual(4, FRows.RowCount, 'total rows');
end;

procedure TDLD2bDerefCallTest.ReceiverTextKeepsDeref;
begin
  var N: Integer:= 0;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if FRows.Cell(I, 'receiver_text') = 'F()^' then
      Inc(N);
  Assert.AreEqual(1, N, 'rows whose receiver text is F()^');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDerefCallTest);

end.
