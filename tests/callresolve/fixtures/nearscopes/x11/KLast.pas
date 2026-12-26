unit KLast;

interface

uses
  KEnum, KConst;

procedure Run;

implementation

procedure Run;
begin
  WriteLn('KLast vfA ', Ord(vfA));
  WriteLn('KLast plA ', Ord(plA));
end;

end.
