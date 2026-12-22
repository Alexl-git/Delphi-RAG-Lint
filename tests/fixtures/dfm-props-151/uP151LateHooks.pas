unit uP151LateHooks;
interface
type
  TLateProc = procedure;
var
  LateHook : TLateProc;
  Late2Hook: TLateProc;
implementation
uses uP151LateA, uP151LateB;
initialization
  LateHook := ShowLate;
  Late2Hook := ShowLate2;
end.
