unit System.Classes;

{ EXT169 COPY-PTR fixture (1.69 block, RES): a library-like unit named like the RTL one that declares the NON-generic
  TList (default Items[Index]: Pointer). The POnly member exists only in the project build (PROJ_P), so COND-SEL
  copies this unit into ProjQ's index. Read by tests\autotest\run_v169_EXT_COPY_PTR.ps1. }

interface

type
  TList = class
  private
    function Get(Index: Integer): Pointer;
  public
{$IFDEF PROJ_P}
    procedure POnly;
{$ENDIF}
    property Items[Index: Integer]: Pointer read Get; default;
  end;

implementation

function TList.Get(Index: Integer): Pointer;
begin
  Result:= nil;
end;

{$IFDEF PROJ_P}
procedure TList.POnly;
begin
end;
{$ENDIF}

end.