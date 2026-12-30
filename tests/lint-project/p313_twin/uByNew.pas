unit uByNew;

interface

procedure RunByNew;

implementation

uses
  uStart, // OK unused-unit-in-uses
  uIdle; // HIT unused-unit-in-uses

procedure RunByNew;
begin
  NewStart;
end;

end.