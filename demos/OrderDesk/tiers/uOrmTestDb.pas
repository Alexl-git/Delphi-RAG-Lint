unit uOrmTestDb;

{ The generated Test.ServerLoad.* units take their database from here. drag-lint does not write this unit: only you
  know which database the tests may change. }

interface

uses
  IuMicObject,
  iLoggingServiceP,
  uMicThreadStorage;

/// <summary>The test database, made anew from orderdesk.sql and server\dl_row_lock.sql at the first call.</summary>
/// <returns>The same storage each time; it lives until the program ends.</returns>
function OrmTestThreadStorage: IThreadStorage;

/// <summary>The log of the tests.</summary>
/// <returns>The same log each time.</returns>
function OrmTestLog: IABZLoggingSys;

implementation

uses
  System.IOUtils,
  FireDAC.Comp.Client,
  uOrderDeskDb;

var
  Connection: TFDConnection;
  Storage: IThreadStorage;
  Log: IABZLoggingSys;

function OrmTestThreadStorage: IThreadStorage;
var
  Database: string;
begin
  if not Assigned(Storage) then
  begin
    Database:= DemoFile('orderdesk-tests.fdb');
    if TFile.Exists(Database) then
      TFile.Delete(Database);
    CreateDatabase(Database, [DemoFile('orderdesk.sql'), DemoFile('server\dl_row_lock.sql')]);
    Connection:= OpenDatabase(Database);
    Storage:= TMicThreadStorage.Create(Connection);
  end;
  Result:= Storage;
end;

function OrmTestLog: IABZLoggingSys;
begin
  if not Assigned(Log) then
    Log:= TLastErrorLog.Create;
  Result:= Log;
end;

initialization

finalization
  Storage:= nil;
  Connection.Free;

end.
