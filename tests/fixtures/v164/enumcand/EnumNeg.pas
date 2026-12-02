unit EnumNeg;

{ v164 ENUMCAND negative fixture: near misses, none of them is used as an enum. }

interface

type
  TEnumNeg = class
  private
    FCount: Integer;
    FName: string;
    FCode: string;
    FLevel: Integer;
    FFlag: Integer;
    FBig: Integer;
  public
    procedure Run(const AOther: string);
  end;

implementation

uses
  System.SysUtils;

procedure TEnumNeg.Run(const AOther: string);
var
  I: Integer;
  S: string;
begin
  { NEG1 a count: the ordering compare taints it }
  if FCount = 0 then Exit;
  if FCount = 1 then FCount := 2;
  if FCount > 5 then FCount := 0;
  { NEG2 free text: a long literal taints it, the blank is neutral }
  if FName = 'Hello world' then Exit;
  if FName = '' then FName := 'x';
  if FName = 'y' then Exit;
  { NEG3 compared with another value }
  if FCode = 'A' then Exit;
  if FCode = 'B' then Exit;
  if FCode = AOther then Exit;
  { NEG4 an integer 0 / 1 pair without a case: a flag, not an enum }
  if FFlag = 0 then FFlag := 1;
  if FFlag = 1 then Exit;
  { NEG5 an integer in arithmetic }
  case FLevel of
    1: FLevel := 2;
    2: FLevel := 3;
  end;
  FLevel := FLevel + 1;
  { NEG6 a call result is no subject }
  if Pos('a', AOther) = 0 then Exit;
  if Length(AOther) = 3 then Exit;
  if Length(AOther) = 4 then Exit;
  { NEG7 one literal only }
  for I := 1 to 3 do
    if S = 'Z' then Exit;
  if S = 'Z' then S := 'Z';
  { NEG8 a case with a range label }
  case FCount of
    1..3: Exit;
    4: Exit;
  end;
  { NEG9 values beyond a byte }
  if FBig = 1000 then Exit;
  if FBig = 2 then Exit;
  if FBig = 3 then Exit;
end;

end.