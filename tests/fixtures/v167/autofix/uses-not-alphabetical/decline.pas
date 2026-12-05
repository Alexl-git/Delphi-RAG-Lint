unit RcfUnit;

{ uses-not-alphabetical autofix DECLINES every finding here (each still fires):
  - mixed layout (two units on one line, one on the next);
  - a comment inside the clause. }

interface

uses
  System.SysUtils, System.Classes,
  System.Math;

procedure RunAll;

implementation

uses
  System.StrUtils,
  System.DateUtils, // dates
  System.Types;

procedure RunAll;
begin
  Writeln(IntToStr(Max(1, 2)) + LeftStr('ab', 1) + TStringList.ClassName + IntToStr(YearOf(Now)) + IntToStr(SizeOf(TPoint)));
end;

end.