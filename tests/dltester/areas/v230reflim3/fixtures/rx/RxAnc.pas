unit RxAnc;

interface

type
  TRxAnc = class
  public
    function Hello: Integer; virtual;
  end;

implementation

function TRxAnc.Hello: Integer;
begin
  Result:= 1;
end;

end.