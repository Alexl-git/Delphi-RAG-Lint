unit RxUnit2;

interface

uses
  RxAnc, RxBack;

type
  TMover2 = class(TRxAnc)
  protected
    FTotal: Integer;
    FBack: TRxBack;
    function Sum: Integer;
  end;

implementation

function TMover2.Sum: Integer;
begin
  Result:= FTotal;
end;

end.
