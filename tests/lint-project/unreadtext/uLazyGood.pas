unit uLazyGood;

interface

function First: string;
function Second: Integer;

implementation

uses
  System.Classes;

var
  Terms: TStringList;

function First: string;
begin
  Result := Terms[0];
end;

function Second: Integer;
begin
  {$I other.inc}
end;

initialization
  {$IFDEF COUNTED}
  Terms := nil;
  {$ENDIF}
  Terms := TStringList.Create;

finalization
  Terms.Free;

end.
