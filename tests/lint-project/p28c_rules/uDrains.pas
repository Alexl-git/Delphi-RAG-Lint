unit uDrains;

interface

type
  TParser = class
    FLeft: Integer;
    FReady: Boolean;
    function Reduce: Boolean;
    procedure Run;
  end;

implementation

function TParser.Reduce: Boolean;
begin
  Dec(FLeft);
  Result := FLeft > 0;
end;

procedure TParser.Run;
begin
  while Self.Reduce do
    ;
  repeat
  until not Reduce;
  while FReady do ; // HIT
  repeat until FReady; // HIT
end;

end.
