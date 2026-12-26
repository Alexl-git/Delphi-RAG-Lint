unit KImplC;

interface

uses
  KEnum;

procedure Run;

implementation

uses
  KConst;

procedure Run;
begin
  WriteLn('KImplC vfA ', Ord(vfA));
  WriteLn('KImplC plA ', Ord(plA));
end;

end.
