unit uEmptyBody;

interface

type
  TBase = class
    procedure Changed; virtual;
    procedure Forgotten;
  end;
  IPlug = interface
    procedure Start;
  end;
  TPlug = class(TInterfacedObject, IPlug)
    procedure Start;
  end;

implementation

procedure TBase.Changed;
begin
end;

procedure TBase.Forgotten; // HIT
begin
end;

procedure TPlug.Start;
begin
end;

// kept for the old packages, does nothing
procedure Old; // HIT
begin
end;

end.
