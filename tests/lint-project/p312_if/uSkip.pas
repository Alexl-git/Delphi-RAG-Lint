unit uSkip;

interface

uses
  uFar; // HIT unused-unit-in-uses

implementation

{$IFDEF OTHER_COMPILER}
  {$I ..\nowhere\other.inc}
{$ENDIF}

end.