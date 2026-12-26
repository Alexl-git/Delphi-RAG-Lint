unit uNoTwins;

interface

procedure NameOfAUnitNotUsed;

implementation

uses
  Unknown.Stubs;

{ The TLoner of uTwins is not visible here. }
procedure NameOfAUnitNotUsed;
var
  Loner: TLoner;
begin
  Loner := TLoner.Create; // MAYBE
  Loner.Tell;
end;

end.
