unit uPurC;

interface

function Far(AValue: Integer): Integer;

implementation

uses
  uPurB;

function Far(AValue: Integer): Integer;
begin
  Result := Over(AValue);
end;

end.