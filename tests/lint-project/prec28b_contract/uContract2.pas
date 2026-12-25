unit uContract2;

{ unused-parameter: three more signatures that something else dictates (PREC28-B). }

interface

type
  TCompare = function(ASelf: TObject; const ALeft: Integer): Integer;

  IFeature = interface
    procedure Update(AForm: TObject; AFlag: Boolean);
  end;

  TFeature = class(TInterfacedObject, IFeature)
  strict private
    procedure Update(AForm: TObject; AFlag: Boolean);
    procedure Helper(ALeft: Integer);
  public
    procedure Run;
  end;

  TBox<T> = class
  private
    FCompare: Pointer;
    function Compare(const ALeft: Integer): Integer;
    function Other(const ALeft: Integer): Integer;
  public
    constructor Create;
  end;

function TwoBodies(AFirst, ASecond, AThird: Integer): Integer;

implementation

{ silent: IFeature declares it, the private section changes nothing }
procedure TFeature.Update(AForm: TObject; AFlag: Boolean);
begin
  Run;
end;

procedure TFeature.Helper(ALeft: Integer);  // HIT
begin
  Run;
end;

procedure TFeature.Run;
begin
  Helper(1);
end;

constructor TBox<T>.Create;
begin
  FCompare := @TBox<T>.Compare;
  Other(1);
end;

{ silent: its address is taken through the class }
function TBox<T>.Compare(const ALeft: Integer): Integer;
begin
  Result := 0;
end;

function TBox<T>.Other(const ALeft: Integer): Integer;  // HIT
begin
  Result := 0;
end;

{ ASecond is read by the body of the other build: silent. AThird is read by neither. }
function TwoBodies(AFirst, ASecond, AThird: Integer): Integer;  // HIT
{$IFNDEF OTHER_BUILD}
begin
  Result := AFirst;
end;
{$ENDIF}
{$IFDEF OTHER_BUILD}
begin
  Result := ASecond;
end;
{$ENDIF}

end.
