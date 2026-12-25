unit uFormatSpec;

interface

uses
  System.SysUtils;

function Money(pValue: Extended): string;
function Broken(pValue: Extended): string;

implementation

function Money(pValue: Extended): string;
begin
  Result := Format('%.n', [pValue]);
end;

function Broken(pValue: Extended): string;
begin
  Result := Format('%.n of %d', [pValue]); // HIT
end;

end.
