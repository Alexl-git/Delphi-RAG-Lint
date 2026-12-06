unit System.Classes;

{ COPYBIND-167 fixture (1.67): a library-like unit named like the RTL one that declares the NON-generic
  TList (default Items[Index]: Pointer), copied into ProjG's index too (PROJ_G). With it the project
  holds two TList types, as YADF does since 1.67 copies System.Classes and System.Generics.Collections. }

interface

type
  TList = class
  private
    function Get(Index: Integer): Pointer;
  public
{$IFDEF PROJ_G}
    procedure GOnly;
{$ENDIF}
    property Items[Index: Integer]: Pointer read Get; default;
  end;

{$IFDEF PROJ_G}
procedure GClassesOnly;
{$ENDIF}

implementation

function TList.Get(Index: Integer): Pointer;
begin
  Result:= nil;
end;

{$IFDEF PROJ_G}
procedure TList.GOnly;
begin
end;

procedure GClassesOnly;
begin
end;
{$ENDIF}

end.