unit uThreadStorageServer;

{ Stub of the ORM3 unit of the same name: only what the generated DI unit uDIContainerConfig references (v169 ORM-TAIL).
  IThreadStorage itself is declared in IuMicObject, as in ORM3. }

interface

uses
  FireDAC.Comp.Client,
  IuMicObject;

type
  TThreadStorageServer = class(TInterfacedObject, IThreadStorage)
  public
    function GetDataBase: TFDConnection;
    function GetTransaction: TFDTransaction;
    function GetUpdateTransaction: TFDTransaction;
  end;

implementation

function TThreadStorageServer.GetDataBase: TFDConnection;
begin
  Result := nil;
end;

function TThreadStorageServer.GetTransaction: TFDTransaction;
begin
  Result := nil;
end;

function TThreadStorageServer.GetUpdateTransaction: TFDTransaction;
begin
  Result := nil;
end;

end.
