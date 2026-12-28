program StockServer;

{$APPTYPE CONSOLE}

uses
  Pipes.Protocol in '..\shared\Pipes.Protocol.pas',
  uPipeServer in 'uPipeServer.pas',
  uStockStore in 'uStockStore.pas',
  uStockCache in 'uStockCache.pas';

begin
  RunPipeServer;
end.