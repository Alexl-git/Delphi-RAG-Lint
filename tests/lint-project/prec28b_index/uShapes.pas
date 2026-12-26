unit uShapes;

{ What the index stores for the shapes PREC28-B changed in the flow lattices (2.8). }

interface

uses
  System.Classes, System.SysUtils;

type
  TPair = record
    Lo, Hi: Integer;
  end;

  TBase = class
    procedure Load(out AValue: Integer; var ACount: Integer; AIn: Integer); virtual;
  end;

  TChild = class(TBase)
  private
    FRaw: Integer;
    FList: TStringList;
    FCount: Integer;
  public
    procedure Load(out AValue: Integer; var ACount: Integer; AIn: Integer); override;
    procedure Overlay;
    function Casted: Integer;
    procedure Bodied(ACount: Integer);
    procedure Ends;
    procedure Throws;
  end;

procedure Fill(var AWord: Word; out AOther: Word);

implementation

procedure Fill(var AWord: Word; out AOther: Word);
begin
  AWord := AWord + 1;
  AOther := 2;
end;

procedure TBase.Load(out AValue: Integer; var ACount: Integer; AIn: Integer);
begin
  AValue := AIn;
  ACount := ACount + AIn;
end;

procedure TChild.Load(out AValue: Integer; var ACount: Integer; AIn: Integer);
begin
  inherited;
  FCount := AValue + ACount;
  FRaw := AIn;
end;

procedure TChild.Overlay;
var
  P: TPair absolute FRaw;
  N: Integer;
begin
  N := FRaw;
  P.Lo := N;
  FCount := P.Hi;
end;

function TChild.Casted: Integer;
var
  A, B: SmallInt;
begin
  A := 1;
  Fill(Word(A), Word(B));
  FCount := A;
  FRaw := B;
  Result := A + B;
end;

procedure TChild.Bodied(ACount: Integer);
begin
  ACount := ACount - 1;
  FRaw := ACount;
  with TChild.Create do
    FCount := ACount;
end;

procedure TChild.Ends;
var
  L: TStringList;
begin
  L := TStringList.Create;
  L.Add('x');
  L.Destroy;
end;

procedure TChild.Throws;
var
  E: Exception;
begin
  E := Exception.Create('x');
  raise E;
end;

end.
