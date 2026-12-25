unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

function Say(const S: string; R: Boolean): Boolean;
begin
  Writeln(S);
  Result:= R;
end;

function SayAny(const S: string; const R: Variant): Variant;
begin
  Writeln(S);
  Result:= R;
end;

procedure One(A: Boolean; V: Variant; O: TObject);
begin
  if A then
    if Say('second', A) then Writeln('both');
  if V then
    if SayAny('second any', V) then Writeln('both any');
  if O <> nil then
    if O.ClassName = 'TObject' then Writeln('object');
end;

procedure Run;
var
  O: TObject;
begin
  One(False, False, nil);
  O:= TObject.Create;
  try
    One(True, True, O);
  finally
    O.Free;
  end;
end;

end.
