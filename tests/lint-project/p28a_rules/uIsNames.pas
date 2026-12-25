unit uIsNames;

interface

uses
  Winapi.Windows;

function IsReady: BOOL;
function IsValid: HRESULT;
function IsCount: Integer; // HIT

implementation

function IsReady: BOOL;
begin
  Result := True;
end;

function IsValid: HRESULT;
begin
  Result := S_OK;
end;

function IsCount: Integer;
begin
  Result := 1;
end;

end.
