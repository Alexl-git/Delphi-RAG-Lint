unit AfUnit;

interface

procedure RunAll;

implementation

type
  TAfNode = class; { kept for the parser }

  TAfOther = class
    FTag: Integer;
  end;

  TAfNode = class
    FOther: TAfOther;
  end;

procedure RunAll;
var
  N: TAfNode;
begin
  N:= TAfNode.Create;
  N.Free;
end;

end.
