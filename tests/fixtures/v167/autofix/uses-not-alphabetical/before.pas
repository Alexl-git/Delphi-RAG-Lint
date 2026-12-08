unit RcfUnit;

{ uses-not-alphabetical autofix (RISKY, manual only): trailing-comma one-per-line (interface) and leading-comma
  one-per-line (implementation); the layout and the indentation are kept, only the names move }

interface

uses
  System.SysUtils,
  System.Classes;

procedure RunAll;

implementation

uses
  System.StrUtils
  , System.Math
  ;

procedure RunAll;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    L.Add(IntToStr(Max(1, 2)) + LeftStr('ab', 1));
    Writeln(L.Text);
  finally
    L.Free;
  end;
end;

end.