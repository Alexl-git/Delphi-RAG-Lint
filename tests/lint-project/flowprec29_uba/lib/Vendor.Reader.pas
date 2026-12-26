unit Vendor.Reader;

interface

type
  TReader = class
    function GetValue(var AValue: Integer): Boolean;
  end;

implementation

function TReader.GetValue(var AValue: Integer): Boolean;
begin
  AValue := 1;
  Result := True;
end;

end.