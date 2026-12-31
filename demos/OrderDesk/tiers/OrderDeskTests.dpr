program OrderDeskTests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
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
  uCUSTOMER_SERVER in 'server\uCUSTOMER_SERVER.PAS',
  uORDERS_SERVER in 'server\uORDERS_SERVER.PAS',
  uORDER_ITEM_SERVER in 'server\uORDER_ITEM_SERVER.PAS',
  uOrderDeskProtocol in 'uOrderDeskProtocol.pas',
  uOrderDeskDb in 'uOrderDeskDb.pas',
  uRowHandler in 'uRowHandler.pas',
  uOrmTestDb in 'uOrmTestDb.pas',
  Test.BinRoundTrip.CUSTOMER in 'tests\Test.BinRoundTrip.CUSTOMER.pas',
  Test.BinRoundTrip.ORDERS in 'tests\Test.BinRoundTrip.ORDERS.pas',
  Test.BinRoundTrip.ORDER_ITEM in 'tests\Test.BinRoundTrip.ORDER_ITEM.pas',
  Test.ServerLoad.CUSTOMER in 'tests\Test.ServerLoad.CUSTOMER.pas',
  Test.ServerLoad.ORDERS in 'tests\Test.ServerLoad.ORDERS.pas',
  Test.ServerLoad.ORDER_ITEM in 'tests\Test.ServerLoad.ORDER_ITEM.pas',
  Test.RowHandler in 'Test.RowHandler.pas',
  Test.ListDelete in 'Test.ListDelete.pas',
  Test.RowLock in 'Test.RowLock.pas';

procedure Run;
var
  Runner: ITestRunner;
begin
  TDUnitX.CheckCommandLine;
  Runner:= TDUnitX.CreateRunner;
  Runner.UseRTTI:= True;
  Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
  if not Runner.Execute.AllPassed then
    ExitCode:= 1;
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
