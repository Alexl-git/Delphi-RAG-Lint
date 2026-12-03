unit TMImpl;

interface

uses
  TMShared;

type
  TCache = class(TInterfacedObject, ICache)
    procedure Put(const pKey: string);
  end;

  TLog = class(TInterfacedObject, ILog)
    procedure Write(const pText: string);
  end;

implementation

procedure TCache.Put(const pKey: string);
begin
end;

procedure TLog.Write(const pText: string);
begin
end;

end.
