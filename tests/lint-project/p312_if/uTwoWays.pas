unit uTwoWays;

interface

procedure Run;

implementation

uses
  uFar; // HIT unused-unit-in-uses

procedure Run;
begin
{$IFDEF OTHER_COMPILER}
  Writeln(FAR_LIMIT);
{$ENDIF}
end;

end.
