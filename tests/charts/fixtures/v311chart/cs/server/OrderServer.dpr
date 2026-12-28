program OrderServer;

{$APPTYPE CONSOLE}

uses
  Pipes.Protocol in '..\shared\Pipes.Protocol.pas',
  uPipeServer in 'uPipeServer.pas',
  uOrderStore in 'uOrderStore.pas';

begin
  RunPipeServer;
end.
