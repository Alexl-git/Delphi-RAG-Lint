unit uByOld;

interface

procedure RunByOld;

implementation

uses
  uStart, // OK unused-unit-in-uses
  uIdle; // HIT unused-unit-in-uses

procedure RunByOld;
begin
  OldStart;
end;

end.