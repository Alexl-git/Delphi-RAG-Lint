unit RMain;

{ EXT169 COND-ORACLE-REST fixture: the shapes C:\TEMP\claude\lanes\v167\COND-ORACLE\REPORT-FINAL.md:56 lists as
  keeping the COPY's qualified name as external_target. Markers R1..R9 name the lines the runner reads. }

interface

uses
  OLib, ODerived;

type
  TMine = class(TODerived)
  public
    function Run: Integer;
  end;

function Main: Integer;

implementation

function TMine.Run: Integer;
begin
  Result:= Size; // R1 bare read of a field inherited from the copy through the library parent
  Result:= Result + Data; // R2 bare read of a property inherited the same way
  OOnly; // R3 bare call of a copy-only member (control)
end;

function Main: Integer;
var
  D: TODerived;
begin
  D:= TODerived.Create;
  Result:= D.Size; // R4 declared-member read (field) through the library type
  Result:= Result + D.Data; // R5 declared-member read (property)
  Result:= Result + D[0]; // R6 index-access default property of the copied ancestor
  D.Foo; // R7 call through the library type (control)
  Result:= Result + GOCount; // R8 bare read of the copied unit's global
  Result:= Result + GO.Size; // R9 member read through a library global typed by the copied class
end;

end.