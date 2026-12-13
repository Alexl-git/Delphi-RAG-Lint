unit ODerived;

{ EXT169 COND-ORACLE-REST fixture: a LIBRARY unit that is never copied (it tests no define) whose class inherits the
  copied TOThing, and whose global GO is typed by it: project code reaches the copy only THROUGH this unit. }

interface

uses
  OLib;

type
  TODerived = class(TOThing)
  public
    procedure Bar;
  end;

var
  GO: TOThing;

implementation

procedure TODerived.Bar;
begin
end;

end.