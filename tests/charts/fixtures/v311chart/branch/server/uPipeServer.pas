unit uPipeServer;

interface

procedure RunPipeServer;

implementation

uses
  System.SysUtils, System.Classes, Winapi.Windows, Pipes.Protocol, uStockStore;

const
  PIPE_NAME = '\\.\pipe\StockServer';
  BUFFER_SIZE = 65536;

function DispatchCommand(const pStore: TStockStore; const pCommand: TCommandID; const pPayload: string; const pReply: TStream): TResponseID;
begin
  case pCommand of
    cmdTableLoad:
      Result:= pStore.HandleTableLoad(pPayload, pReply);
  else
    Result:= rspError;
  end;
end;

procedure RunPipeServer;
var
  Pipe  : THandle;
  Store : TStockStore;
  Buffer: TBytes;
  Count : DWORD;
  Reply : TBytesStream;
  Code  : Byte;
begin
  SetLength(Buffer, BUFFER_SIZE);
  Store:= TStockStore.Create;
  Pipe:= CreateNamedPipe(PIPE_NAME, PIPE_ACCESS_DUPLEX, PIPE_TYPE_MESSAGE or PIPE_READMODE_MESSAGE, 1, BUFFER_SIZE, BUFFER_SIZE, 0, nil);
  while ConnectNamedPipe(Pipe, nil) and ReadFile(Pipe, Buffer[0], BUFFER_SIZE, Count, nil) do
  begin
    Reply:= TBytesStream.Create;
    Code:= 0;
    Reply.WriteBuffer(Code, SizeOf(Code));
    Code:= Ord(DispatchCommand(Store, TCommandID(Buffer[0]), TEncoding.UTF8.GetString(Buffer, 1, Count - 1), Reply));
    Reply.Position:= 0;
    Reply.WriteBuffer(Code, SizeOf(Code));
    WriteFile(Pipe, Reply.Memory^, Reply.Size, Count, nil);
    Reply.Free;
    DisconnectNamedPipe(Pipe);
  end;
  Store.Free;
end;

end.