unit declines;

interface

type
  TChild = class
  private
    FValue: Integer;
  public
    procedure Shadow(pValue: Integer);
    procedure Member(pName: string);
    procedure Clash(pCount: Integer);
  end;

  TRec = record
    pName: string;
  end;

implementation

procedure TChild.Shadow(pV: Integer);
begin
  FValue:= pV;
end;

procedure TChild.Member(pText: string);
var
  LRec: TRec;
begin
  with LRec do
    pName:= pText;
end;

procedure TChild.Clash(pC: Integer);
var
  pCount: Integer;
begin
  pCount:= pC;
  FValue:= pCount;
end;

end.
