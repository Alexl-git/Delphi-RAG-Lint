unit UsesOrder;

{ uses-not-alphabetical fixture (PLAN-RULES-167 F3.4) }

interface

uses
  System.SysUtils,
  System.Classes;

implementation

uses
  Bravo,
  {$IFDEF NEVER_DEFINED_RCF3} Alpha, {$ENDIF}
  Charlie,
  Zulu, Yankee, Xray;

end.