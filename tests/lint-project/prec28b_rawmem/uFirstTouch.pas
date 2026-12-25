unit uFirstTouch;

{ managed-type-raw-memory: clearing a local record before its first use drops nothing (PREC28-B). }

interface

type
  TInfo = record
    Name: string;
    Size: Integer;
  end;

procedure Fresh;
procedure Handed(out AInfo: TInfo);
procedure Short;
procedure Used;
procedure Again;
procedure Passed(var AInfo: TInfo);

implementation

procedure Fresh;
var
  Info: TInfo;
begin
  FillChar(Info, SizeOf(Info), 0);
  Info.Size := 1;
end;

procedure Handed(out AInfo: TInfo);
begin
  FillChar(AInfo, SizeOf(AInfo), 0);
end;

procedure Short;
var
  Text: ShortString;
begin
  Text := 'a';
  FillChar(Text, SizeOf(Text), 0);
end;

procedure Used;
var
  Info: TInfo;
begin
  Info.Name := 'a';
  FillChar(Info, SizeOf(Info), 0); // HIT
end;

procedure Again;
var
  Info: TInfo;
  I: Integer;
begin
  for I := 1 to 2 do
  begin
    FillChar(Info, SizeOf(Info), 0); // HIT
    Info.Name := 'a';
  end;
end;

procedure Passed(var AInfo: TInfo);
begin
  FillChar(AInfo, SizeOf(AInfo), 0); // HIT
end;

end.
