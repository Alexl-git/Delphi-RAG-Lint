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
  pHolder.Lines.BeginUpdate;
  try
    for I:= 1 to 3 do
      pHolder.Lines.Add(IntToStr(I));
  finally
    pHolder.Lines.EndUpdate;
  end;
end;

procedure FillMore(pHolder: TAfHolder);
var
  I: Integer;
begin
  I:= 0;
  pHolder.Lines.BeginUpdate;
  try
    while I < 3 do
    begin
      pHolder.Lines.Add(IntToStr(I));
      Inc(I);
    end;
  finally
    pHolder.Lines.EndUpdate;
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
