unit KOwn;

interface

uses
  KEnum;

const
  vfA = 44;

procedure Run;

implementation

uses
  KConst;

procedure Run;
begin
  WriteLn('KOwn vfA ', Ord(vfA));
end;

end.
