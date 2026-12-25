unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Variants;

type
  TBox = class
    Flag: Boolean;
  end;

var
  Box: TBox;

function Swap: Boolean;
begin
  Box.Free;
  Box:= TBox.Create;
  Result:= True;
end;

procedure One(V: Variant; I: Integer);
var
  B: Boolean;
begin
  if V then B:= True else B:= False;
  Writeln(B);
  if I > 0 then B:= True else B:= False;
  Writeln(B);
  if I > 0 then B:= False else B:= True;
  Writeln(B);
  if Swap then Box.Flag:= True else Box.Flag:= False;
  Writeln(Box.Flag);
end;

procedure Run;
begin
  One(5, 1);
  One(0, 0);
  FreeAndNil(Box);
end;

end.
