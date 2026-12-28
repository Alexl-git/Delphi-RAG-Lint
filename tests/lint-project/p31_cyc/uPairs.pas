unit uPairs;

interface

type
  IParent = interface
    ['{5E0C3D0E-0B0C-4F0B-9C2B-3D5E0C1A2B02}']
    procedure Tell;
  end;

  IChild = interface
    ['{5E0C3D0E-0B0C-4F0B-9C2B-3D5E0C1A2B03}']
    procedure Hear;
  end;

  TChild = class(TInterfacedObject, IChild) // HIT interface-reference-cycle
  private
    FParent: IParent;
  public
    constructor Create(const AParent: IParent);
    procedure Hear;
  end;

  TParent = class(TInterfacedObject, IParent)
  private
    FChild: IChild;
  public
    procedure Tell;
  end;

implementation

constructor TChild.Create(const AParent: IParent);
begin
  inherited Create;
  FParent := AParent;
end;

procedure TChild.Hear;
begin
  FParent.Tell;
end;

procedure TParent.Tell;
begin
  FChild := TChild.Create(Self);
end;

end.