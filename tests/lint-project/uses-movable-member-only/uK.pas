unit uK;

interface

type
  TK = class
  public
    function KName: string;
  end;

implementation

function TK.KName: string;
begin
  Result:= 'k';
end;

end.