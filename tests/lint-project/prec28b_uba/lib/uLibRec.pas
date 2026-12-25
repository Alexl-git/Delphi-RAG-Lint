unit uLibRec;

interface

type
  TLibContext = record
    Count: Integer;
    function Open(AMode: Integer): Integer;
  end;

implementation

function TLibContext.Open(AMode: Integer): Integer;
begin
  Count:= AMode;
  Result:= Count;
end;

end.