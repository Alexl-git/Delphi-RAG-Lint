unit RcfUnit;

{ uses-not-alphabetical autofix: the all-on-one-line layout }

interface

procedure RunAll;

implementation

uses System.Classes, System.Math, System.StrUtils, System.SysUtils;

procedure RunAll;
begin
  Writeln(IntToStr(Max(1, 2)) + LeftStr('ab', 1) + TStringList.ClassName);
end;

end.