unit uImpl;

interface

uses
  uIntf;

type
  TStoreImpl = class(TInterfacedObject, IDataSvc<TObject>)
  public
    function Save(const Obj: TObject): Boolean;
    function Load(const pObj: TObject): Boolean;
    procedure Extra(Count: Integer);
  end;

  TPlain = class(TObject)
  public
    function Save(const Obj: TObject): Boolean;
  end;

implementation

function TStoreImpl.Save(const Obj: TObject): Boolean;
begin
  Result:= Obj <> nil;
end;

function TStoreImpl.Load(const pObj: TObject): Boolean;
begin
  Result:= pObj <> nil;
end;

procedure TStoreImpl.Extra(Count: Integer);
begin
  if Count > 0 then Exit;
end;

function TPlain.Save(const Obj: TObject): Boolean;
begin
  Result:= Obj <> nil;
end;

end.
