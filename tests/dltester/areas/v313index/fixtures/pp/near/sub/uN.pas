unit uN;
interface
{$I opt.inc}
{$IFDEF HIGHOPT}
procedure High1;
{$ELSE}
procedure Low1;
{$ENDIF}
implementation
{$IFDEF HIGHOPT}
procedure High1; begin end;
{$ELSE}
procedure Low1; begin end;
{$ENDIF}
end.
