unit Reader;

interface

uses
  Alias;

implementation

uses
  Plain, Lists;

function Filled: TLines;
begin
  Result:= TLines.Create;
  Result.AddAll(3);
end;

procedure Late;
begin
  TBox.Make(1);
end;

end.
