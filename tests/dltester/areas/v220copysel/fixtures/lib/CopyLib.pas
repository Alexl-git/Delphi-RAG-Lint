unit CopyLib;

{ v220 COPYSEL fixture: the library unit a project defining PROJ_X copies into its index. Its active code
  also hangs on CopyLib.inc, so the library's "is this unit current" check must read the include. }

{$I CopyLib.inc}

interface

type
  TCopyBase = class
  public
    procedure Run;
{$IFDEF PROJ_X}
    procedure Extra;
{$ENDIF}
{$IFDEF COPYSEL_INC}
    procedure FromInc;
{$ENDIF}
  end;

implementation

procedure TCopyBase.Run;  // dl:ok empty-procedure-body@4fc5 -- REVIEWED 2026-12-21 LZ22-7: fixture value
begin
end;

{$IFDEF PROJ_X}
procedure TCopyBase.Extra;
begin
  Run;
end;
{$ENDIF}

{$IFDEF COPYSEL_INC}
procedure TCopyBase.FromInc;
begin
  Run;
end;
{$ENDIF}

end.