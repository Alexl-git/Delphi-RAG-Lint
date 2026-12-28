unit uStored;

{ float-equality-comparison: two stored copies of one number are the same number or they are not. }

interface

uses
  System.Classes;

type
  TFormat = class
  public
    Spacing: Single;
    FOffset: Single;
  end;

  TPart = class
  private
    FUsl: Double;
    FLsl: Double;
    FFormat: TFormat;
    FLimit: Double;
    procedure ChangeSpacing(AValue: Single);
    procedure SetSpacing(const Value: Single);
    procedure CheckLimit(const Value: Double);
  public
    function SameFormat(AOther: TFormat): Boolean;
    procedure Merge(ASource: TFormat);
    procedure Draw;
    function AtLimit(ADim: Double): Boolean;
    function Reached(ASource: TFormat): Boolean;
  end;

type
  TSpot = record
    X, Y: Double;
  end;

function HueOf(R, G, B: Double): Integer;
function Vertical(const AFrom, ATo: TSpot): Boolean;

implementation

uses
  System.Math;

procedure TPart.ChangeSpacing(AValue: Single);
begin
  FFormat.Spacing := AValue;
end;

procedure TPart.SetSpacing(const Value: Single);
begin
  if FFormat.Spacing = Value then // OK float-equality-comparison
    Exit;
  ChangeSpacing(Value);
end;

procedure TPart.CheckLimit(const Value: Double);
begin
  if FLimit = Value then // HIT float-equality-comparison
    Exit;
  Draw;
end;

function TPart.SameFormat(AOther: TFormat): Boolean;
begin
  Result := (AOther <> nil) and (FFormat.Spacing = AOther.Spacing); // OK float-equality-comparison
end;

function TPart.Reached(ASource: TFormat): Boolean;
begin
  FFormat.Spacing := ASource.FOffset * 1.1;
  Result := (ASource <> nil) and (FFormat.Spacing = ASource.Spacing); // HIT float-equality-comparison
end;

procedure TPart.Merge(ASource: TFormat);
var
  Wanted: Single;
begin
  Wanted := ASource.FOffset;
  if FFormat.Spacing <> Wanted then // OK float-equality-comparison
    ChangeSpacing(Wanted);
end;

procedure TPart.Draw;
begin
  if FUsl = FLsl then // OK float-equality-comparison
    Exit;
  FLimit := FUsl;
end;

function TPart.AtLimit(ADim: Double): Boolean;
begin
  Result := False;
  if ADim = FUsl then // HIT float-equality-comparison
    Result := True;
end;

function HueOf(R, G, B: Double): Integer;
var
  Top, Mean: Double;
begin
  Top := Max(R, Max(G, B));
  Mean := (R + G + B) / 3;
  Result := 0;
  if R = Top then // OK float-equality-comparison
    Result := 1
  else if G = Top then // OK float-equality-comparison
    Result := 2;
  if B = Mean then // HIT float-equality-comparison
    Result := 3;
end;

function Vertical(const AFrom, ATo: TSpot): Boolean;
begin
  Result := False;
  if AFrom.X = ATo.X then // HIT float-equality-comparison
    Result := True;
end;

end.