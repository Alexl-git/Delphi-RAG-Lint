unit uTwoLibraries;

{ rtl-result-discarded: two used units have a Twice, and one of them writes. No line is reported but the one that names the unit. }

interface

procedure Drop(pNumber: Integer);

implementation

uses
  LibText,
  LibOther;

procedure Drop(pNumber: Integer);
begin
  Twice(pNumber);
  LibOther.Twice(pNumber);
  LibText.Twice(pNumber); // HIT
end;

end.
