unit uHost;

interface

function HostCalc(AValue: Integer): Integer;

implementation

uses
  uUtil;

function HostCalc(AValue: Integer): Integer;
var
  Shared: Integer;
begin
  Shared := AValue;
  {$I uBody.inc}
end;

end.