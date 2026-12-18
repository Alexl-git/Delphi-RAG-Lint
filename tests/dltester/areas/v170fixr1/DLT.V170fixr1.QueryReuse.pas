unit DLT.V170fixr1.QueryReuse;

/// <summary>1.70 lane FIXR1, the purity-stage EIntOverflow of the Win64 library run: FireDAC adds sqlite3_changes()
/// -- the rows of the connection's LAST write, re-reported by every later SELECT -- to a per-command Integer
/// (FExecuteCount, FireDAC.Phys.pas:8299) on every Open until the command is unprepared. AttachQueryReuse bounds
/// that sum by unpreparing a long-lived query once the counter reaches a limit.</summary>
/// <remarks>In-memory SQLite, no engine run. The tester links the RELEASE FireDAC DCUs (no overflow check), so the
/// test reads the counter itself (the command's monitor item 'ExecuteCount') instead of waiting for the raise.
/// X* = the contract (RED before the lane). Category v170fixr1.</remarks>

interface

uses
  DUnitX.TestFramework,
  Data.DB,
  FireDAC.Comp.Client;

type
  /// <summary>AttachQueryReuse on a SELECT opened many times after a bulk write.</summary>
  [TestFixture]
  [Category('v170fixr1')]
  TDLV170QueryReuseTest = class
  strict private
    FConn: TFDConnection;
    function ExecuteCountOf(pQuery: TFDQuery): Int64;
  public
    /// <summary>Opens an in-memory SQLite database and writes WRITE_ROWS rows in one statement.</summary>
    [Setup] procedure Setup;
    /// <summary>Closes the database.</summary>
    [TearDown] procedure TearDown;
    /// <summary>X1: after OPENS opens of a guarded SELECT the FireDAC counter never passes LIMIT by more than one
    /// open's worth of stale changes (unguarded it reaches OPENS x (WRITE_ROWS + 1)), and every open returned the same answer.</summary>
    [Test] procedure Q1_X1_CounterBounded;
  end;

implementation

uses
  System.SysUtils,
  System.Variants,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Def,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FIXR1: FireDAC registers its definitions in the unit's initialization
  FireDAC.Stan.Async,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FIXR1: FireDAC async executor, registered in the unit's initialization
  FireDAC.Phys.SQLite,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FIXR1: FireDAC SQLite driver, registered in the unit's initialization
  FireDAC.DApt,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FIXR1: FireDAC data adapter, registered in the unit's initialization
  DRagLint.Storage.SQLite;

const
  WRITE_ROWS = 1000;  { the bulk write whose count every later SELECT re-reports }
  LIMIT      = 50000; { the counter value that unprepares, for the test (production: QUERY_REPREPARE_AT) }
  OPENS      = 120;   { opens of the SELECT: more than two guard cycles }
  SQL_MAKE   = 'CREATE TABLE t(x INTEGER)';
  SQL_FILL   = 'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1000) INSERT INTO t SELECT i FROM n';
  SQL_READ   = 'SELECT COUNT(*) AS c FROM t WHERE x > :lo';
  MONI_EXECUTE_COUNT = 0;  { TFDPhysCommand's monitor item 0 = 'ExecuteCount' }

procedure TDLV170QueryReuseTest.Setup;
begin
  FConn:= TFDConnection.Create(nil);
  FConn.DriverName:= 'SQLite';
  FConn.Params.Values['Database']:= ':memory:';
  FConn.LoginPrompt:= False;
  FConn.Open;
  FConn.ExecSQL(SQL_MAKE);
  FConn.ExecSQL(SQL_FILL);
end;

procedure TDLV170QueryReuseTest.TearDown;
begin
  FreeAndNil(FConn);
end;

{ FireDAC's FExecuteCount of pQuery's command, read through the command's monitor adapter; -1 when unprepared. }
function TDLV170QueryReuseTest.ExecuteCountOf(pQuery: TFDQuery): Int64;
var
  M    : IFDMoniAdapter;
  Name : string;
  Value: Variant;
  Kind : TFDMoniAdapterItemKind;
begin
  Result:= -1;
  if (pQuery.Command.CommandIntf = nil) or not Supports(pQuery.Command.CommandIntf, IFDMoniAdapter, M) then Exit;
  M.GetItem(MONI_EXECUTE_COUNT, Name, Value, Kind);
  Result:= Value;
end;

procedure TDLV170QueryReuseTest.Q1_X1_CounterBounded;
begin
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= SQL_READ;
    AttachQueryReuse(Q, LIMIT);
    var MaxCount: Int64:= 0;
    var Wrong: Integer:= 0;
    for var I: Integer:= 1 to OPENS do
    begin
      Q.ParamByName('lo').AsInteger:= 0;
      Q.Open;
      if Q.FieldByName('c').AsInteger <> WRITE_ROWS then Inc(Wrong);
      var C: Int64:= ExecuteCountOf(Q);
      if C > MaxCount then MaxCount:= C;
      Q.Close;
    end;
    Assert.AreEqual(0, Wrong, 'opens with a wrong answer');
    Assert.IsTrue(MaxCount < LIMIT + WRITE_ROWS + 1, Format('ExecuteCount peaked at %d', [MaxCount]));
  finally
    Q.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170QueryReuseTest);

end.