unit uConstMember;

interface

procedure ShowuConstMember;

implementation

uses
  uMaker,
  uK;  // HIT uses-global-census

procedure ShowuConstMember;
begin
  Writeln(K_ONE);
  MakeThing.RunThing;
end;

end.
