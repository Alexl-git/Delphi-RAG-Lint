unit uSr1;
{ EXT169-RES-A close evidence SR-1: an other-case call `power(..)` reaches the library function Power although the
  library also holds a field named power (fixed 1.67 STORE-CASE b536cf9c8). }
interface
uses LibMath;
procedure Probe(C: TCalc);
implementation
procedure Probe(C: TCalc);
var
  D: Double;
begin
  D := power(D, 2.2); { sr1-bare }
  D := C.power(D, 2.2); { sr1-member }
end;
end.