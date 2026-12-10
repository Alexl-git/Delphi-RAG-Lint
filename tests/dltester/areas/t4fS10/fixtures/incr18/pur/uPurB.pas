unit uPurB;

interface

function Top(AValue: Integer): Integer;
function Over(AValue: Integer): Integer;
function UsesGone(AValue: Integer): Integer;
function Apart(AValue: Integer): Integer;

implementation

uses
  uPurA;

function Top(AValue: Integer): Integer;
begin
  Result := Mid(AValue) + 1;
end;

function Over(AValue: Integer): Integer;
begin
  Result := Top(AValue) + 1;
end;

function UsesGone(AValue: Integer): Integer;
begin
  Result := Gone(AValue);
end;

function Apart(AValue: Integer): Integer;
begin
  Result := AValue * 3;
end;

end.