unit DeclLib;

{ v220 COPYSEL2 fixture: a library unit whose active code hangs on an IF name lookup (Declared) AND
  that tests a project define (PROJ_Y) without that define changing any code. The library walk
  evaluates Declared() with no used-unit source; a project run has the library DB as its source.
  Cond-select must compare both sides in the library walk's context, so PROJ_Y alone copies nothing. }

interface

{$IF Declared(DL_COPYSEL2_NO_SUCH_NAME)}
type
  TDeclProbe = class
  end;
{$IFEND}

{$IFDEF PROJ_Y}{$ENDIF} { one line: an inactive CR blanks to a space, which IS a difference }

implementation

end.
