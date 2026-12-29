unit MrWith;

interface

procedure Go(pStone: TObject);

implementation

uses
  LibA, LibB, MrTools;

procedure Go(pStone: TObject);
var
  Jar: TJar;
begin
  with Jar do
    Size:= Pick(1); // with_name
end;

end.
