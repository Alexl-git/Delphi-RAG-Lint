unit uCaseAlias;

interface

uses
  CaseAliasA;

procedure Poke(P: Pointer);

implementation

procedure Poke(P: Pointer);
begin
  PSOCKADDR_X_LH(P)^.sin_x:= 1;
end;

end.
