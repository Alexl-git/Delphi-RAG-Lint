unit uHolder;

interface

uses
  System.Classes;

type
  TPoint3 = record
    X, Y, Z: Integer;
    constructor Create(pX, pY, pZ: Integer);
  end;

  THolder = class
  private
    FPoint: TPoint3;
    FNames: TStringList;
    FLost: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
  end;

implementation

constructor TPoint3.Create(pX, pY, pZ: Integer);
begin
  X := pX;
  Y := pY;
  Z := pZ;
end;

constructor THolder.Create;
begin
  inherited Create;
  FPoint := TPoint3.Create(1, 2, 3);
  FNames := TStringList.Create;
  FLost := TStringList.Create; // HIT
end;

destructor THolder.Destroy;
begin
  FNames.Destroy;
  inherited Destroy;
end;

end.
