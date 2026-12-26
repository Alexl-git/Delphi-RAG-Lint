unit uListed;

interface

uses
  System.Classes;

type
  TPile = class
    FNames: TStringList;
    function Exists(const pName: string): Boolean;
    function First(const pName: string): string;
    procedure Take(const pName: string);
    procedure Drop(const pName: string);
  end;

implementation

function TPile.Exists(const pName: string): Boolean;
begin
  Result := FNames.IndexOf(pName) >= 0;
end;

function TPile.First(const pName: string): string;
var
  Idx: Integer;
begin
  Result := '';
  if FNames.IndexOf(pName) > -1 then
  begin
    Idx := FNames.IndexOf(pName);
    Result := FNames[Idx];
  end;
end;

procedure TPile.Take(const pName: string);
begin
  if Exists(pName) then
    FNames.Delete(FNames.IndexOf(pName));
end;

procedure TPile.Drop(const pName: string);
begin
  FNames.Delete(FNames.IndexOf(pName)); // HIT
end;

end.
