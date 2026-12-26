unit KImpl;

interface

uses
  KConst;

procedure Run;

implementation

uses
  KEnum;

procedure Run;
begin
  WriteLn('KImpl vfA ', Ord(vfA));
  WriteLn('KImpl plA ', Ord(plA));
end;

end.
