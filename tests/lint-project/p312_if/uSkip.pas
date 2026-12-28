unit uSkip;

interface

uses
  uFar; // HIT unused-unit-in-uses

function Depth: Integer;

implementation

function Depth: Integer;
begin
  Result := 1;
end;

{$IFDEF OTHER_COMPILER}
  {$I ..\nowhere\other.inc}
{$ENDIF}

end.