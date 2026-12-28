unit uPipeServer;

interface

procedure RunPipeServer;

implementation

uses
  System.SysUtils, System.Classes, Winapi.Windows, Pipes.Protocol, uOrderStore;

const
  PIPE_NAME = '\\.\pipe\OrderServer';
  BUFFER_SIZE = 65536;

function DispatchCommand(const pStore: TOrderStore; const pCommand: TCommandID; const pData, pReply: TStream): TResponseID;
begin
  case pCommand of
    cmdTableLoad:
      Result:= pStore.HandleTableLoad(pReply);
    cmdDelta:
      Result:= pStore.HandleDelta(pData);
  else
    Result:= rspError;
  end;
end;

procedure Answer(const pPipe: THandle; const pStore: TOrderStore);
var
  Buffer     : TBytes;
  Count      : DWORD;
  Start      : Integer;
  Data, Reply: TBytesStream;
  Code       : Byte;
begin
  SetLength(Buffer, BUFFER_SIZE);
  if not ReadFile(pPipe, Buffer[0], BUFFER_SIZE, Count, nil) then
    Exit;
  Start:= 1;
  while Buffer[Start] <> 0 do
    Inc(Start);
  Data:= TBytesStream.Create(Copy(Buffer, Start + 1, Integer(Count) - Start - 1));
  Reply:= TBytesStream.Create;
  try
    Code:= 0;
    Reply.WriteBuffer(Code, SizeOf(Code));
    Code:= Ord(DispatchCommand(pStore, TCommandID(Buffer[0]), Data, Reply));
    Reply.Position:= 0;
    Reply.WriteBuffer(Code, SizeOf(Code));
    WriteFile(pPipe, Reply.Memory^, Reply.Size, Count, nil);
  finally
    Reply.Free;
    Data.Free;
  end;
end;

procedure RunPipeServer;
var
  Pipe : THandle;
  Store: TOrderStore;
begin
  Store:= TOrderStore.Create;
  try
    while True do
    begin
      Pipe:= CreateNamedPipe(PIPE_NAME, PIPE_ACCESS_DUPLEX, PIPE_TYPE_MESSAGE or PIPE_READMODE_MESSAGE, 1, BUFFER_SIZE, BUFFER_SIZE, 0, nil);
      ConnectNamedPipe(Pipe, nil);
      Answer(Pipe, Store);
      FlushFileBuffers(Pipe);
      DisconnectNamedPipe(Pipe);
      CloseHandle(Pipe);
    end;
  finally
    Store.Free;
  end;
end;

end.
