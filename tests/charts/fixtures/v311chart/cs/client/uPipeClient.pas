unit uPipeClient;

interface

uses
  System.Classes, Pipes.Protocol;

type
  TPipeClient = class
  public
    function ExecuteCommand(const pCommand: TCommandID; const pText: string; const pData, pReply: TStream): TResponseID;
  end;

implementation

uses
  System.SysUtils, Winapi.Windows;

const
  PIPE_NAME = '\\.\pipe\OrderServer';
  BUFFER_SIZE = 65536;

function TPipeClient.ExecuteCommand(const pCommand: TCommandID; const pText: string; const pData, pReply: TStream): TResponseID;
var
  Request: TBytesStream;
  Head   : TBytes;
  Buffer : TBytes;
  Count  : DWORD;
begin
  Request:= TBytesStream.Create;
  try
    Head:= TEncoding.UTF8.GetBytes(Chr(Ord(pCommand)) + pText + #0);
    Request.WriteBuffer(Head, Length(Head));
    if pData <> nil then
      Request.CopyFrom(pData, 0);
    SetLength(Buffer, BUFFER_SIZE);
    if not CallNamedPipe(PIPE_NAME, Request.Memory, Request.Size, Buffer, BUFFER_SIZE, Count, NMPWAIT_WAIT_FOREVER) then
      RaiseLastOSError;
    pReply.WriteBuffer(Buffer[1], Count - 1);
    pReply.Position:= 0;
    Result:= TResponseID(Buffer[0]);
  finally
    Request.Free;
  end;
end;

end.
