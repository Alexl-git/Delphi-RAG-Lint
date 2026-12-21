unit uExtRd;

interface

procedure Run(const N: string);

implementation

uses
  X2.Lib.Strs, System.SysUtils;

procedure Run(const N: string);
var
  I: Integer;
  S: string;
begin
  I:= X2.Lib.Strs.X2Cmp(1, 2);
  I:= x2.LIB.strs.X2Cmp(3, 4);
  I:= I + System.Length(N);
  S:= IntToStr(I);
  I:= Length(S);
end;

end.
