unit uIoOk;

interface

uses
  System.Classes;

type
  TOwnList = class(TStringList)
  public
    procedure LoadFromFile(const AName: string);
    procedure Load;
  end;

  THolder2 = class
  private
    FTick: Integer; // OK referenced-never-set
  public
    function Late: Boolean;
  end;

  TSpan = record
    First: Integer;
    Last: Integer;
  end;

  TOuter = record
    Head: TSpan;
  end;

procedure Bump(AOther: THolder2);
procedure Ask;

implementation

var
  GName: array[0..63] of Char; // OK read-never-assigned
  GOuter: TOuter; // OK read-never-assigned
  GSpan: TSpan; // OK read-never-assigned
  ZeroSpan: TSpan; // OK read-never-assigned

procedure Step(var AValue: Integer);
begin
  AValue := AValue + 1;
end;

procedure GetName(ABuffer: PChar; ASize: Integer);
begin
  if ASize > 0 then ABuffer^ := 'x';
end;

procedure TOwnList.LoadFromFile(const AName: string);
begin
  Add(AName);
end;

procedure TOwnList.Load;
begin
  LoadFromFile('settings.ini'); // OK default-encoding-io
end;

function THolder2.Late: Boolean;
begin
  Result := FTick > 3;
end;

  TOuter = record
    Head: TSpan;
  end;

procedure Bump(AOther: THolder2);
begin
  Step(AOther.FTick);
end;

procedure Ask;
var
  N: Integer;
begin
  GetName(GName, 64);
  if GName[0] = 'x' then Exit;
  with GSpan do
    First := 3;
  with GOuter.Head do
    First := 4;
  N := GOuter.Head.First + GSpan.First + ZeroSpan.Last;
  Writeln(N);
end;

end.
