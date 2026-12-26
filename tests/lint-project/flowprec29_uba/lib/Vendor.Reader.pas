unit Vendor.Reader;

interface

type
  TReader = class
    function GetValue(var AValue: Integer): Boolean;
  end;

var
  { a routine of a DLL, bound at run time; Other.Flat has one of this name that takes the number by value }
  Measure: function(AHandle: Integer; var AFitted: Integer): Integer;

implementation

function TReader.GetValue(var AValue: Integer): Boolean;
begin
  AValue := 1;
  Result := True;
end;

end.