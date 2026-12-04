unit AfUnit;

interface

procedure RunAll;

implementation

uses
  System.Classes, System.SysUtils;

type
  TAfHolder = class
  private
    FNodes: TStringList;
  public
    property Nodes: TStringList read FNodes;
  end;

procedure Fill(pHolder: TAfHolder);
var
  I: Integer;
begin
  for I:= 1 to 3 do
    pHolder.Nodes.Add(IntToStr(I));
end;

procedure RunAll;
var
  H: TAfHolder;
begin
  H:= TAfHolder.Create;
  try
    Fill(H);
  finally
    H.Free;
  end;
end;

end.
