unit RlAnc;

interface

type
  TRlAnc = class
  public
    function Hello: Integer; virtual;
  end;

implementation

function TRlAnc.Hello: Integer;
begin
  Result:= 1;
end;

end.