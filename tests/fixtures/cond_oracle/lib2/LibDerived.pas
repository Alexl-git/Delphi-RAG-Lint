unit LibDerived;

{ COND-ORACLE fixture (1.67, SPEC-COND-INDEX section 3, resolve pass): a LIBRARY unit that is never
  copied (its own code tests no define) whose class inherits the copied TLibThing
  (tests\fixtures\cond_index\lib\LibUnit.pas). A project chain through it reaches the copy. }

interface

uses
  LibUnit;

type
  TLibDerived = class(TLibThing)
  public
    procedure Bar;
  end;

implementation

procedure TLibDerived.Bar;
begin
end;

end.