unit CrBase;

interface

type
  TItemA = class
  public
    constructor Create; virtual;
    procedure Touch;
  end;

  TItemB = class(TItemA)
  public
    constructor Create; override;
  end;

  TItemClass = class of TItemA;

implementation

constructor TItemA.Create;
begin
  inherited Create;
end;

procedure TItemA.Touch;
begin
end;

constructor TItemB.Create;
begin
  inherited Create;
end;

end.