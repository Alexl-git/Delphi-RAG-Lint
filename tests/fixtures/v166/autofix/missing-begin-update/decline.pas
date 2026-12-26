unit AfUnit;

interface

procedure RunAll;

implementation

uses
  System.Classes, System.SysUtils;

type
  TAfMemo = class
  private
    FNodes: TStringList;
  public
    property Nodes: TStringList read FNodes;
  end;

procedure Fill(pHolder: TAfMemo);
var
  I: Integer;
begin
  for I:= 1 to 3 do
    pHolder.Nodes.Add(IntToStr(I));
end;

procedure RunAll;
var
  H: TAfMemo;
begin
  H:= TAfMemo.Create;
  try
    Fill(H);
  finally
    H.Free;
  end;
end;

end.
