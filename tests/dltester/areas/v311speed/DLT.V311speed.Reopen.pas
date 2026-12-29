unit DLT.V311speed.Reopen;

/// <summary>Opening an index that is up to date raises no exception inside.</summary>
/// <remarks>Category v311speed, found in 2.12: every index and lint-all run added each of about 50 columns again and swallowed "duplicate column
/// name". In a debug build, whose exception handler looks at each one, that took four seconds a run, and the battery makes thousands of them.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The second opening of an index.</summary>
  [TestFixture]
  [Category('v311speed')]
  TDLTV311ReopenTest = class
  public
    /// <summary>Counts the Delphi exceptions while an index is opened for the second time.</summary>
    [Test] procedure SecondOpeningRaisesNothing;
    /// <summary>A column that is missing is still added, one that is there is left alone, and a missing table is still an error.</summary>
    [Test] procedure MissingColumnIsAdded;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  FireDAC.Phys.SQLiteWrapper,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DLT.WorkDir;

const
  DELPHI_EXCEPTION = $0EEDFADE;

var
  GRaised: Integer;

{ Sees every exception of the process before its handlers do, and passes it on. }
function CountRaise(pInfo: PExceptionPointers): Integer; stdcall;
const
  CONTINUE_SEARCH = 0;
begin
  if pInfo.ExceptionRecord.ExceptionCode = DELPHI_EXCEPTION then Inc(GRaised);
  Result:= CONTINUE_SEARCH;
end;

function AddVectoredExceptionHandler(pFirst: ULONG; pHandler: Pointer): Pointer; stdcall; external kernel32;
function RemoveVectoredExceptionHandler(pHandle: Pointer): ULONG; stdcall; external kernel32;

function RaisedIn(const pWork: TProc): Integer;
begin
  GRaised:= 0;
  var Handler: Pointer:= AddVectoredExceptionHandler(1, @CountRaise);
  try
    pWork();
  finally
    RemoveVectoredExceptionHandler(Handler);
  end;
  Result:= GRaised;
end;

procedure TDLTV311ReopenTest.SecondOpeningRaisesNothing;
begin
  var Work: string:= TDLWorkDir.New('reopen');
  try
    var Db: string:= TPath.Combine(Work, 'x.sqlite');
    var Open: TProc:= procedure
      begin
        var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db);
        Store.Migrate;
      end;
    Open();
    var Caught: string:= '';
    var Planted: TProc:= procedure begin try raise EArgumentException.Create('planted') except on E: EArgumentException do Caught:= E.Message; end; end;
    Assert.AreEqual(1, RaisedIn(Planted), 'control: a raise is counted');
    Assert.AreEqual('planted', Caught);
    Assert.AreEqual(0, RaisedIn(Open), 'exceptions of the second opening');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV311ReopenTest.MissingColumnIsAdded;
begin
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  try
    Conn.Params.DriverID:= 'SQLite';
    Conn.Params.Database:= ':memory:';
    Conn.Open;
    Conn.ExecSQL('CREATE TABLE t (a INTEGER PRIMARY KEY)');
    var Columns: TFunc<string>:= function: string begin Result:= string(Conn.ExecSQLScalar('SELECT group_concat(name) FROM pragma_table_info(''t'')')); end;
    ExecAdditiveDDL(Conn, 'ALTER TABLE t ADD COLUMN b TEXT NOT NULL DEFAULT ''''');
    Assert.AreEqual('a,b', Columns(), 'added');
    ExecAdditiveDDL(Conn, 'ALTER TABLE t ADD COLUMN B TEXT');
    Assert.AreEqual('a,b', Columns(), 'left alone');
    Assert.WillRaise(procedure begin ExecAdditiveDDL(Conn, 'ALTER TABLE nowhere ADD COLUMN b TEXT'); end, ESQLiteNativeException, 'no such table');
  finally
    Conn.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311ReopenTest);

end.
