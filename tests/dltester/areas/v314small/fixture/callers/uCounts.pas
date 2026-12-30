unit uCounts;

interface

procedure OkNumber(ACount: Cardinal);
procedure OkCompared(ACount: Cardinal);
procedure HitZero(ACount: Cardinal);
procedure HitOpen(ACount: Cardinal);
procedure HitWeakLook(ACount: Cardinal);

implementation

procedure OkNumber(ACount: Cardinal);
var
  I: Cardinal;
begin
  for I:= 0 to ACount - 1 do Writeln(I);
end;

procedure OkCompared(ACount: Cardinal);
var
  I: Cardinal;
begin
  for I:= 0 to ACount - 1 do Writeln(I);
end;

procedure HitZero(ACount: Cardinal);
var
  I: Cardinal;
begin
  for I:= 0 to ACount - 1 do Writeln(I); // HIT
end;

procedure HitOpen(ACount: Cardinal);
var
  I: Cardinal;
begin
  for I:= 0 to ACount - 1 do Writeln(I); // HIT
end;

procedure HitWeakLook(ACount: Cardinal);
var
  I: Cardinal;
begin
  for I:= 0 to ACount - 1 do Writeln(I); // HIT
end;

end.
