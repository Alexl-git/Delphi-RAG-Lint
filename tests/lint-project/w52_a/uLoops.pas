unit uLoops;

interface

procedure Shrink(N: Integer);
procedure Leave(N: Integer);
procedure Swallow(N: Integer);
procedure Skip(N: Integer);

implementation

uses
  System.SysUtils;

procedure Shrink(N: Integer);
var
  I, J: Integer;
begin
  for I:= 0 to N do // HIT for-bound-modified-in-body
    for J:= 0 to 9 do
      if J = I then
      begin
        Dec(N);
        Break;
      end;
end;

procedure Leave(N: Integer);
var
  I: Integer;
begin
  for I:= 0 to N do // OK for-bound-modified-in-body
    if I = 5 then
    begin
      Dec(N);
      Break;
    end;
  Writeln(N);
end;

procedure Swallow(N: Integer);
var
  I: Integer;
begin
  for I:= 0 to N do // HIT for-bound-modified-in-body
    try
      if I = 5 then
      begin
        N:= 3;
        raise Exception.Create('five');
      end;
    except
      on E: Exception do Writeln(E.Message);
    end;
end;

procedure Skip(N: Integer);
var
  I, J: Integer;
begin
  for I:= 0 to N do // OK for-bound-modified-in-body
    for J:= 0 to 9 do
      if J = I then
      begin
        Dec(N);
        Exit;
      end;
end;

end.
