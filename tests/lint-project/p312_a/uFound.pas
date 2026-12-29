unit uFound;

interface

type
  TLayers = class
  end;

  TLayer = class
    constructor Create(ALayers: TLayers);
  end;

  TView = class
  public
    Layers: TLayers;
  end;

  TBaseItem = class
  public
    constructor Create(AOwner: TObject); virtual;
    procedure Move; virtual;
    procedure Paint; virtual;
    procedure Shift; virtual;
  end;

  TMover = interface
    procedure Shift;
  end;

  TItem = class(TBaseItem, TMover)
  private
    FLayer: TLayer;
    FSpare: TLayer;
    FView: TView;
    procedure MoverShift;
  public
    constructor Create(AOwner: TObject; ACount: Integer); // OK hides-ancestor-virtual
    procedure TMover.Shift = MoverShift; // OK hides-ancestor-virtual
    procedure Move; {$IFDEF VER80} override; {$ENDIF} // OK hides-ancestor-virtual
    procedure Paint; // HIT hides-ancestor-virtual
  end;

  TOther = class(TBaseItem)
  public
    constructor Create(AOwner: TObject); // HIT hides-ancestor-virtual
  end;

function PlaceOf(const ANames: array of string; const AName: string): Integer;
function PlaceBehind(const ANames: array of string; const AName: string): Integer;

implementation

constructor TLayer.Create(ALayers: TLayers);
begin
end;

constructor TBaseItem.Create(AOwner: TObject);
begin
end;

procedure TBaseItem.Move;
begin
end;

procedure TBaseItem.Paint;
begin
end;

procedure TBaseItem.Shift;
begin
end;

constructor TItem.Create(AOwner: TObject; ACount: Integer);
begin
  FLayer := TLayer.Create(FView.Layers); // OK field-created-not-freed
  FSpare := TLayer.Create(nil); // HIT field-created-not-freed
end;

procedure TItem.MoverShift;
begin
end;

procedure TItem.Move;
begin
end;

procedure TItem.Paint;
begin
end;

constructor TOther.Create(AOwner: TObject);
begin
end;

function PlaceOf(const ANames: array of string; const AName: string): Integer;
var
  I: Integer;
  Found: Boolean;
begin
  Result := -1;
  Found := False;
  for I := 0 to High(ANames) do
    if ANames[I] = AName then
    begin
      Found := True;
      Break;
    end;
  if not Found then
    Exit;
  Result := I; // OK loop-var-after-loop
end;

function PlaceBehind(const ANames: array of string; const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(ANames) do
    if ANames[I] = AName then
      Break;
  Result := I + 1; // HIT loop-var-after-loop
end;

end.
