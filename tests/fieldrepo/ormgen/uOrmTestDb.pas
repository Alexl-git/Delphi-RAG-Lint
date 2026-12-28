unit uOrmTestDb;

{ drag-lint 1.67 lane ORM167 (ORM redo T11): the unit a test project writes ONCE for the Test.ServerLoad.<T> units
  `repo gen-orm-tests` generates -- it hands out the thread storage and the log the generated SERVER tests give
  TDataService_<T>_SERVER. This one is the drag-lint test stand-in: a PRIVATE embedded Firebird database
  (DLT.FbScratch) named by the environment:
    DL_ORMTEST_FBLIB  fbclient.dll of the private embed (Providers = Engine13: local files only)
    DL_ORMTEST_FDB    the database file; created on first use when it does not exist
    DL_ORMTEST_DDL    a file of DDL statements, one per line, run when the file is created
  An ORM3 project writes its own: a thread storage on a TEST database, never a production one. }

interface

uses
  IuMicObject,
  iLoggingServiceP;

/// <summary>The thread storage (connection and transactions) the generated SERVER tests run on.</summary>
/// <returns>One storage per process, connected on first use.</returns>
/// <exception cref="Exception">DL_ORMTEST_FBLIB or DL_ORMTEST_FDB is not set (EOrmTestDbError).</exception>
function OrmTestThreadStorage: IThreadStorage;

/// <summary>The log the generated SERVER tests hand the data services.</summary>
/// <returns>A log that writes warnings and errors to the console and drops the rest.</returns>
function OrmTestLog: IABZLoggingSys;

/// <summary>The text of the last exception a data service logged; the call clears it.</summary>
/// <returns>'' when none was logged since the last call.</returns>
function OrmTestLastError: string;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.Intf,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.ConsoleUI.Wait,
  FireDAC.DApt,
  FireDAC.Comp.Client;

type
  { a missing environment setting }
  EOrmTestDbError = class(Exception);

  TTestThreadStorage = class(TInterfacedObject, IThreadStorage)
  private
    FLink: TFDPhysFBDriverLink;
    FConn: TFDConnection;
    FTransaction: TFDTransaction;
    FUpdate: TFDTransaction;
    procedure CreateFile(const pDbFile: string);
  public
    constructor Create;
    destructor Destroy; override;
    function GetDataBase: TFDConnection;
    function GetTransaction: TFDTransaction;
    function GetUpdateTransaction: TFDTransaction;
  end;

  TTestLog = class(TInterfacedObject, IABZLoggingSys)
  public
    procedure Warning(const AMsg: string; const AContext: TLogContext);
    procedure Trace(const AMsg: string; const AContext: TLogContext);
    procedure LogFireDACError(E: Exception; const AContext: TLogContext);
    procedure LogException(E: Exception; const AMsg: string; const AContext: TLogContext);
    procedure LogTransactionCommit(const AContext: TLogContext);
    procedure LogTransactionRollback(const AMsg: string; const AContext: TLogContext);
    procedure LogMessage(AType: TMessageType; const AMsg: string; ALevel: Integer);
  end;

var
  GStorage: IThreadStorage;
  GLog: IABZLoggingSys;
  GLastError: string;

function EnvOrRaise(const pName: string): string;
begin
  Result:= GetEnvironmentVariable(pName);
  if Result = '' then
    raise EOrmTestDbError.CreateFmt('uOrmTestDb: %s is not set', [pName]);
end;

{ 2.11: a create that fails half way (the shared memory of all Firebirds of the computer is busy) leaves an empty file, and every later
  connection then said 'Reached the end of the file'. So the file goes away, the reason is written down, and there is another attempt. }
procedure TTestThreadStorage.CreateFile(const pDbFile: string);
const
  ATTEMPTS = 5;
  PAUSE_MS = 500;
begin
  for var Attempt: Integer:= 1 to ATTEMPTS do
    try
      FConn.Open;
      for var Ddl: string in TFile.ReadAllLines(EnvOrRaise('DL_ORMTEST_DDL')) do
        if Ddl.Trim <> '' then
          FConn.ExecSQL(Ddl);
      Exit;
    except
      on E: Exception do
      begin
        Writeln('LOG create ', pDbFile, ', attempt ', Attempt, ': ', E.Message);
        FConn.Close;
        if TFile.Exists(pDbFile) then
          TFile.Delete(pDbFile);
        if Attempt = ATTEMPTS then
          raise;
        Sleep(PAUSE_MS);
      end;
    end;
end;

constructor TTestThreadStorage.Create;
var
  DbFile: string;
  IsNew: Boolean;
begin
  inherited Create;
  FLink:= TFDPhysFBDriverLink.Create(nil);
  FLink.VendorLib:= EnvOrRaise('DL_ORMTEST_FBLIB');
  DbFile:= EnvOrRaise('DL_ORMTEST_FDB');
  IsNew:= not TFile.Exists(DbFile);
  FConn:= TFDConnection.Create(nil);
  FConn.LoginPrompt:= False;
  FConn.Params.Text:= 'DriverID=FB' + sLineBreak + 'Database=' + DbFile + sLineBreak + 'User_Name=SYSDBA' + sLineBreak +
    'Password=unused' + sLineBreak + 'CharacterSet=UTF8' + (if IsNew then sLineBreak + 'OpenMode=Create' + sLineBreak +  // dl:ok hardcoded-connection-string@8fdc -- v167 ORM167: a private embedded Firebird of the test (Providers = Engine13, local files only): the user name is the embedded default, the password is ignored
    'SQLDialect=3' else '');
  FConn.ResourceOptions.MacroCreate:= False;
  FConn.ResourceOptions.MacroExpand:= False;
  FConn.ResourceOptions.EscapeExpand:= False;
  { the statements a test runs on the connection itself see what Save committed (the FB default is a snapshot) }
  FConn.TxOptions.Isolation:= xiReadCommitted;
  if IsNew then
    CreateFile(DbFile)
  else
    FConn.Open;
  FTransaction:= TFDTransaction.Create(nil);
  FTransaction.Connection:= FConn;
  FUpdate:= TFDTransaction.Create(nil);
  FUpdate.Connection:= FConn;
  { started and ended by the data service only (Load / Save): a transaction FireDAC started on its own (to prepare the
    save command) would turn the StartTransaction of Save into a savepoint and its Commit into a release, so the row
    would never be committed }
  FTransaction.Options.AutoStart:= False;
  FUpdate.Options.AutoStart:= False;
end;

destructor TTestThreadStorage.Destroy;
begin
  if FConn <> nil then
    FConn.Close;
  FUpdate.Free;
  FTransaction.Free;
  FConn.Free;
  FLink.Free;
  inherited Destroy;
end;

function TTestThreadStorage.GetDataBase: TFDConnection;
begin
  Result:= FConn;
end;

function TTestThreadStorage.GetTransaction: TFDTransaction;
begin
  Result:= FTransaction;
end;

function TTestThreadStorage.GetUpdateTransaction: TFDTransaction;
begin
  Result:= FUpdate;
end;

procedure TTestLog.Warning(const AMsg: string; const AContext: TLogContext);
begin
  Writeln('LOG warning: ', AMsg);
end;

procedure TTestLog.Trace(const AMsg: string; const AContext: TLogContext);
begin
  { traces are dropped }
end;

procedure TTestLog.LogFireDACError(E: Exception; const AContext: TLogContext);
begin
  GLastError:= E.Message;
  Writeln('LOG FireDAC error: ', E.Message);
end;

procedure TTestLog.LogException(E: Exception; const AMsg: string; const AContext: TLogContext);
begin
  GLastError:= E.Message;
  Writeln('LOG exception: ', AMsg, ': ', E.Message);
end;

procedure TTestLog.LogTransactionCommit(const AContext: TLogContext);
begin
  { commits are dropped }
end;

procedure TTestLog.LogTransactionRollback(const AMsg: string; const AContext: TLogContext);
begin
  { a rollback after a miss is expected; the warning that follows it says enough }
end;

procedure TTestLog.LogMessage(AType: TMessageType; const AMsg: string; ALevel: Integer);
begin
  if AType <> mtInfo then
    Writeln('LOG message: ', AMsg);
end;

function OrmTestThreadStorage: IThreadStorage;
begin
  if GStorage = nil then
    GStorage:= TTestThreadStorage.Create;
  Result:= GStorage;
end;

function OrmTestLog: IABZLoggingSys;
begin
  if GLog = nil then
    GLog:= TTestLog.Create;
  Result:= GLog;
end;

function OrmTestLastError: string;
begin
  Result:= GLastError;
  GLastError:= '';
end;

end.
