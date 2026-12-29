unit uT;
interface
uses uK;
{$DEFINE ONLYDEFINE}
{$DEFINE BOTH}
function Mode: string;
implementation
function Mode: string;
begin
{$IF LEVEL > 1}
  Result := 'high';
{$ELSEIF (LEVEL = 0) and FEATURE_ON}
  Result := 'low';
{$ELSE}
  Result := 'none';
{$IFEND}
end;
{$IF Defined(ONLYDEFINE) and (CompilerVersion > 20)} {$IFEND}
{$IF BOTH = 1} {$IFEND}
{$IF uK.LEVEL = 0} {$IFEND}
{$IF
   Declared(TKnown) and
   Declared( KnownProc ) and Declared(uK.KnownVar) and not Declared(Nowhere)}
{$IFEND}
{$IF Declared(LIMIT)} {$IFEND}
{$IFDEF NEVERSET} {$IF LEVEL = 5} {$IFEND} {$ENDIF}
end.
