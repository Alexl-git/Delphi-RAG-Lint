unit uDot;
interface
uses LibEnums, uEnums;
type
  TOwn = (wOne);
  TClassed = class
  public type
    TNested = (nestedOne);
  end;
const
{$IF Declared(lpOne)} LibPlainBare = 1; {$IFEND}
{$IF Declared(lsOne)} LibScopedBare = 1; {$IFEND}
{$IF Declared(LibEnums.lsOne)} LibScopedUnitBare = 1; {$IFEND}
{$IF Declared(TLibScoped.lsOne)} LibScopedDotted = 1; {$IFEND}
{$IF Declared(LibEnums.TLibScoped.lsOne)} LibScopedFull = 1; {$IFEND}
{$IF Declared(LibEnums.TLibPlain.lpOne)} LibPlainFull = 1; {$IFEND}
{$IF Declared(TOwn.wOne)} OwnDotted = 1; {$IFEND}
{$IF Declared(TOwn.NoSuch)} OwnNoSuch = 1; {$IFEND}
{$IF Declared(TClassed.TNested.nestedOne)} OwnNested = 1; {$IFEND}
{$IF Declared(TScoped.sOne)} OtherDotted = 1; {$IFEND}
{$IF Declared(uEnums.TScoped.sOne)} OtherFull = 1; {$IFEND}
{$IF Declared(uEnums.TPlain.pOne)} OtherPlainFull = 1; {$IFEND}
{$IF Declared(uEnums.sOne)} OtherUnitBare = 1; {$IFEND}
{$IF Declared(TNowhere.sOne)} NowhereDotted = 1; {$IFEND}
  AlwaysHere = 1;
implementation
end.
