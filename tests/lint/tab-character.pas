unit TabCharacterFixture;
{ tab-character (v167 RC-F2): one finding per line holding a TAB byte, at the first TAB. }

interface

implementation

procedure Run;
var
  X: Integer;
  S: string;
begin
	X := 1;
  X := 2;	// trailing comment after a TAB
  X := 3;
  S := #9;
  S := 'a	b';
  X := 4;		X := 5;
end;

end.