unit uH;

interface

type
  THStr = record helper for string
    function Twice: string;
  end;

implementation

function THStr.Twice: string;
begin
  Result:= Self + Self;
end;

end.