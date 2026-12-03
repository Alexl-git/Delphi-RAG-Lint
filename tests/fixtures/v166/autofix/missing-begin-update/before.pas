unit AfUnit;

interface

procedure RunAll;

implementation

uses
  System.Classes, System.SysUtils;

type
  TAfHolder = class
  private
    FLines: TStringList;
  public
    property Lines: TStringList read FLines;
  end;

procedure Fill(pHolder: TAfHolder);
var
  I: Integer;
begin
  for I:= 1 to 3 do
    pHolder.Lines.Add(IntToStr(I));
end;

procedure FillMore(pHolder: TAfHolder);
var
  I: Integer;
begin
  I:= 0;
  while I < 3 do
  begin
    pHolder.Lines.Add(IntToStr(I));
    Inc(I);
  end;
end;

procedure RunAll;
var
  H: TAfHolder;
begin
  H:= TAfHolder.Create;
  try
    Fill(H);
    FillMore(H);
  finally
    H.Free;
  end;
end;

end.
