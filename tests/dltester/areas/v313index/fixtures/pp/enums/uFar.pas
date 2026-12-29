unit uFar;
interface
uses uEnums;
{$IF Declared(sOne)}
procedure FarScoped;
{$IFEND}
{$IF Declared(pOne)}
procedure FarPlain;
{$IFEND}
{$IF Declared(soOne)}
procedure FarSetOf;
{$IFEND}
implementation
{$IF Declared(sOne)}
procedure FarScoped; begin end;
{$IFEND}
{$IF Declared(pOne)}
procedure FarPlain; begin end;
{$IFEND}
{$IF Declared(soOne)}
procedure FarSetOf; begin end;
{$IFEND}
end.
