unit OLib;

{ EXT169 COND-ORACLE-REST fixture (1.69 block, RES): a library-like unit whose project build differs (OOnly exists
  only under PROJ_O), so COND-SEL copies it into ProjR's index. TOThing carries a public field, a property and a
  default indexed property; GOCount is a unit-level variable. Read by run_v169_EXT_COND_ORACLE_REST.ps1. }

interface

type
  TOThing = class
  private
    FData: Integer;
    function GetItem(Index: Integer): Integer;
  public
    Size: Integer;
    procedure Foo;
{$IFDEF PROJ_O}
    procedure OOnly;
{$ENDIF}
    property Data: Integer read FData;
    property Items[Index: Integer]: Integer read GetItem; default;
  end;

var
  GOCount: Integer;

implementation

function TOThing.GetItem(Index: Integer): Integer;
begin
  Result:= Index;
end;

procedure TOThing.Foo;
begin
end;

{$IFDEF PROJ_O}
procedure TOThing.OOnly;
begin
end;
{$ENDIF}

end.