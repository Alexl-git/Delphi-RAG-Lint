unit RxTarget;

interface

uses
  System.Classes;

type
  TRxTarget = class
  public
    function Value: Integer;
  end;

function RunTarget: Integer;

implementation

const
  CValue = 7;

function TRxTarget.Value: Integer;
begin
  Result:= CValue;
end;

function RunTarget: Integer;
var
  T: TRxTarget;
begin
  T:= TRxTarget.Create;
  try
    Result:= T.Value;
  finally
    T.Free;
  end;
end;

end.
