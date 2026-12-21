unit Report;

interface

uses
  Shapes;

procedure PrintArea(pShape: TDisc);
procedure PrintAll;
procedure PrintCaption(pShape: TDisc);
procedure ShowTotal(pA, pB: Double);

implementation

uses
  System.SysUtils, System.Classes;

procedure PrintArea(pShape: TDisc);
begin
  WriteLn(FormatArea(pShape.Area, 3));
end;

procedure PrintAll;
var
  C: TDisc;
  S: TTile;
  Lines: TStringList;
begin
  C:= TDisc.Create(2);
  S:= TTile.Create(3);
  Lines:= TStringList.Create;
  try
    C.Name:= 'disc';
    S.Name:= 'tile';
    Lines.Add(C.Describe);
    Lines.Add(S.Describe);
    Lines.Add(KindName(skCircle));
    with C do
      Lines.Add(Name + ' perimeter ' + FormatArea(Perimeter, 1));
    PrintArea(C);
    WriteLn(Lines.Text);
  finally
    Lines.Free;
    S.Free;
    C.Free;
  end;
end;

procedure PrintCaption(pShape: TDisc);
begin
  WriteLn(pShape.Caption);
end;

procedure ShowTotal(pA, pB: Double);
var
  Total: Double;
begin
  Total:= pA * pA;
  Total:= Total + pB * 2;
  WriteLn(FormatArea(Total, 2));
end;

end.
