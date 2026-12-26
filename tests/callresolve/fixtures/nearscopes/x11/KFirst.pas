unit KFirst;

interface

uses
  KConst, KEnum;

procedure Run;

implementation

procedure Run;
begin
  WriteLn('KFirst vfA ', Ord(vfA));
  WriteLn('KFirst plA ', Ord(plA));
end;

end.
