unit uPipeClient;

interface

uses
  System.Classes, Pipes.Protocol;

type
  TPipeClient = class
  public
    function ExecuteCommand(const pCommand: TCommandID; const pText: string; const pReply: TStream): TResponseID;
  end;

implementation

uses
  System.SysUtils, Winapi.Windows;

const
  PIPE_NAME = '\\.\pipe\StockServer';
  BUFFER_SIZE = 65536;

function TPipeClient.ExecuteCommand(const pCommand: TCommandID; const pText: string; const pReply: TStream): TResponseID;
var
  Request, Buffer: TBytes;
  Count: DWORD;
begin
  Request:= TEncoding.UTF8.GetBytes(Chr(Ord(pCommand)) + pText);
  SetLength(Buffer, BUFFER_SIZE);
  if not CallNamedPipe(PIPE_NAME, Request, Length(Request), Buffer, BUFFER_SIZE, Count, NMPWAIT_WAIT_FOREVER) then
    RaiseLastOSError;
  pReply.WriteBuffer(Buffer[1], Count - 1);
  pReply.Position:= 0;
  Result:= TResponseID(Buffer[0]);
end;

end.