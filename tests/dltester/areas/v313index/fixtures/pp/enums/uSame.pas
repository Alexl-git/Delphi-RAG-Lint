unit uSame;
interface
type
  TBefore = (bOne);
  TInside = ({$SCOPEDENUMS ON}iOne, iTwo);
  TLate = (lOne, {$SCOPEDENUMS OFF} lTwo);
  TOff = (fOne);
(*$SCOPEDENUMS ON*)
{$PUSHOPT}
{$SCOPEDENUMS OFF}
  TPushed = (uOne);
{$POPOPT}
  TPopped = (oOne);
{$SCOPEDENUMS OFF}
{$R-,SCOPEDENUMS ON}
  TListed = (dOne);
{$SCOPEDENUMS OFF}
{$IFDEF NEVERSET}
{$SCOPEDENUMS ON}
{$ENDIF}
  TDead = (eOne);
{$I scoped.inc}
  TIncluded = (nOne);
{$IF Declared(bOne)} procedure HasBefore; {$IFEND}
{$IF Declared(iOne)} procedure HasInside; {$IFEND}
{$IF Declared(lTwo)} procedure HasLate; {$IFEND}
{$IF Declared(fOne)} procedure HasOff; {$IFEND}
{$IF Declared(uOne)} procedure HasPushed; {$IFEND}
{$IF Declared(oOne)} procedure HasPopped; {$IFEND}
{$IF Declared(dOne)} procedure HasListed; {$IFEND}
{$IF Declared(eOne)} procedure HasDead; {$IFEND}
{$IF Declared(nOne)} procedure HasIncluded; {$IFEND}
implementation
{$IF Declared(bOne)} procedure HasBefore; begin end; {$IFEND}
{$IF Declared(iOne)} procedure HasInside; begin end; {$IFEND}
{$IF Declared(lTwo)} procedure HasLate; begin end; {$IFEND}
{$IF Declared(fOne)} procedure HasOff; begin end; {$IFEND}
{$IF Declared(uOne)} procedure HasPushed; begin end; {$IFEND}
{$IF Declared(oOne)} procedure HasPopped; begin end; {$IFEND}
{$IF Declared(dOne)} procedure HasListed; begin end; {$IFEND}
{$IF Declared(eOne)} procedure HasDead; begin end; {$IFEND}
{$IF Declared(nOne)} procedure HasIncluded; begin end; {$IFEND}
end.
