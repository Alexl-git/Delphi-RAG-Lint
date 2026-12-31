unit uLazyInc;

interface

function First: string;
function Second: Integer;

implementation

uses
  System.Classes;

var
  Words: TStringList;

function First: string;
begin
  Result := Words[0];
end;

function Second: Integer;
begin
  {$I second.inc}
end;

initialization
  Words := TStringList.Create;

finalization
  Words.Free;

end.
