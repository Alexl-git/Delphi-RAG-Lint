unit uLazyOff;

interface

function First: string;
function Second: Integer;

implementation

uses
  System.Classes;

var
  Names: TStringList;

function First: string;
begin
  Result := Names[0];
end;

function Second: Integer;
begin
  {$IFDEF COUNTED}
  Result := Names.Count;
  {$ELSE}
  Result := 0;
  {$ENDIF}
end;

initialization
  Names := TStringList.Create;

finalization
  Names.Free;

end.
