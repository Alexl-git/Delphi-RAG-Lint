unit RxUnit3;

interface

uses
  System.SysUtils, RxAnc;

type
  TMover3 = class(TRxAnc)
  protected
    FErr: Exception;
    function Code: Integer;
  end;

implementation

function TMover3.Code: Integer;
begin
  Result:= Ord(FErr = nil);
end;

end.
