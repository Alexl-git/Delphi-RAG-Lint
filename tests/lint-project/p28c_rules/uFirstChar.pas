unit uFirstChar;

interface

procedure Send(const pDrive, pText: string);

implementation

procedure Send(const pDrive, pText: string);
var
  Drive, Copied: string;
  First: PChar;
begin
  Drive := pDrive + ':'#0;
  First := @Drive[1];
  Writeln(First^);
  Copied := pText;
  First := @Copied[1]; // HIT
  Writeln(First^);
end;

end.
