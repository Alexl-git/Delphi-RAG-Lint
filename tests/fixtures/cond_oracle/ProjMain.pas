unit ProjMain;

{ COND-ORACLE fixture: project code whose calls reach the copied LibUnit only THROUGH library units
  (LibDerived, LibMaker), so the resolve pass asks the library oracle. DLTester DLT.T4ds1.CondOracle names the
  lines below by their marker comment (O1 ... O11); keep each marker on its call's line. }

interface

uses
  LibUnit,
  LibDerived,
  LibMaker;

type
  TMine = class(TLibDerived)
  public
    procedure Run;
  end;

procedure Main;

implementation

procedure TMine.Run;
begin
  Bar;
  XOnly; // O10 bare call inside a project method: inherited through the library parent from the copy
  Foo; // O11
end;

procedure Main;
var
  D: TLibDerived;
  M: TMine;
  T: TLibThing;
begin
  D:= TLibDerived.Create;
  D.Foo; // O1 library type, member of the copied ancestor
  D.XOnly; // O2 member only the copy declares (PROJ_X)
  MakeThing.Foo; // O3 through a library routine typed by the copied class
  MakeThing.XOnly; // O4
  GThing.Foo; // O5 through a library global typed by the copied class
  M:= TMine.Create;
  M.Foo; // O6 project class, library parent, copied grand-parent
  M.XOnly; // O7
  D.Bar; // O8 member of the non-copied library class itself
  T:= D;
  T.Foo; // O9 the copied type named directly: the project's own symbol
  M.Run;
  D.Free;
end;

end.