program OrderDeskServer;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  IuMicObject in 'shared\IuMicObject.PAS',
  uMicStreamTypes in 'shared\uMicStreamTypes.PAS',
  uMicBinaryStream in 'shared\uMicBinaryStream.PAS',
  uMicObjectBase in 'shared\uMicObjectBase.PAS',
  iCUSTOMER in 'shared\iCUSTOMER.PAS',
  uCUSTOMER in 'shared\uCUSTOMER.PAS',
  iORDERS in 'shared\iORDERS.PAS',
  uORDERS in 'shared\uORDERS.PAS',
  iORDER_ITEM in 'shared\iORDER_ITEM.PAS',
  uORDER_ITEM in 'shared\uORDER_ITEM.PAS',
  CommonExceptions in 'server\CommonExceptions.PAS',
  iLoggingServiceP in 'server\iLoggingServiceP.PAS',
  uMicColumnValues in 'server\uMicColumnValues.PAS',
  uMicFieldHelpers in 'server\uMicFieldHelpers.PAS',
  uMicNextNumber in 'server\uMicNextNumber.PAS',
  uMicThreadStorage in 'server\uMicThreadStorage.PAS',
  uMicServerDataService in 'server\uMicServerDataService.PAS',
  uMicServerListService in 'server\uMicServerListService.PAS',
  uMicServerLockService in 'server\uMicServerLockService.PAS',
  uMicServerLockService in 'server\uMicServerLockService.PAS',
  uCUSTOMER_SERVER in 'server\uCUSTOMER_SERVER.PAS',
  uORDERS_SERVER in 'server\uORDERS_SERVER.PAS',
  uORDER_ITEM_SERVER in 'server\uORDER_ITEM_SERVER.PAS',
  uOrderDeskProtocol in 'uOrderDeskProtocol.pas',
  uOrderDeskDb in 'uOrderDeskDb.pas',
  uRowHandler in 'uRowHandler.pas',
  uRowServer in 'uRowServer.pas';

procedure Run;
var
  Server: TRowServer;
  Database: string;
begin
  Database:= DemoFile('orderdesk.fdb');
  CreateDatabase(Database, [DemoFile('orderdesk.sql'), DemoFile('server\dl_row_lock.sql')]);
  Server:= TRowServer.Create(Database);
  try
    Writeln(Format('OrderDesk server on %s:%d, press Enter to stop', [SERVER_ADDRESS, SERVER_PORT]));
    Readln;
  finally
    Server.Free;
  end;
end;

begin
  try
    Run;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode:= 1;
    end;
  end;
end.
