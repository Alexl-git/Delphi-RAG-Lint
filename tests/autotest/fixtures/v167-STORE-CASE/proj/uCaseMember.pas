unit uCaseMember;

interface

type
  TBox = class
  public
    Items: Integer;
  end;

function CountOf(ABox: TBox): Integer;
function CountExact(ABox: TBox): Integer;

implementation

function CountOf(ABox: TBox): Integer;
begin
  Result:= ABox.items;
end;

function CountExact(ABox: TBox): Integer;
begin
  Result:= ABox.Items;
end;

end.
