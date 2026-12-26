unit uWithNew;

{ with-on-temporary: a counted object the block hands to an interface is released by that reference (PREC28-B). }

interface

type
  INumbers = interface
    ['{5B0C7E0B-6C1E-4E58-9E0B-0F3C0B9B1A01}']
    procedure Fill;
  end;

  TNumbers = class(TInterfacedObject, INumbers)
  public
    FCount: Integer;
    FSelf: Pointer;
    procedure Fill;
  end;

  TPlain = class
  public
    FCount: Integer;
    procedure Fill;
  end;

procedure Build(out AResult: INumbers);
procedure Lose;

implementation

procedure TNumbers.Fill;
begin
  FCount := 1;
end;

procedure TPlain.Fill;
begin
  FCount := 1;
end;

procedure Build(out AResult: INumbers);
begin
  with TNumbers.Create do
  begin
    FCount := 2;
    IInterface(AResult) := IInterface(FSelf);
  end;
end;

procedure Lose;
begin
  with TPlain.Create do // HIT
    Fill;
end;

end.
