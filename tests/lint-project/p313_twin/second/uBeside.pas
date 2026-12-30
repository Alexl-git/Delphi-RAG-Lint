unit uBeside;

{ Ends silent: the copy of uStart in this folder has OldStart in a branch the index does not see, only the other copy shows it. }

interface

procedure RunBeside;

implementation

uses
  uStart; // OK unused-unit-in-uses

procedure RunBeside;
begin
  OldStart;
end;

end.