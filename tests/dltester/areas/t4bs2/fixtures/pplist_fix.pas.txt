unit UNITNAME;

interface

type
  IShape = interface
    procedure Draw(Size: Integer);
  end;

  TBase = class
  public
    procedure Plain(Count: Integer);
    procedure Hook(Depth: Integer); virtual;
    procedure Store(FName: string);
    procedure Single(N: Integer);
  end;

  TChild = class(TBase)
  public
    procedure Hook(Depth: Integer); override;
  end;

  TShape = class(TInterfacedObject, IShape)
  public
    procedure Draw(Size: Integer);
  end;

implementation

procedure TBase.Plain(Count: Integer);
begin
  Count:= Count + 1;
end;

procedure TBase.Hook(Depth: Integer);
begin
  Depth:= Depth + 1;
end;

procedure TBase.Store(FName: string);
begin
  FName:= FName + 'x';
end;

procedure TBase.Single(N: Integer);
begin
  N:= N + 4;
end;

procedure TChild.Hook(Depth: Integer);
begin
  Depth:= Depth + 2;
end;

procedure TShape.Draw(Size: Integer);
begin
  Size:= Size + 3;
end;

end.
