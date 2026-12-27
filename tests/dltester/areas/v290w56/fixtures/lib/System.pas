unit System;
{ A small stand-in for the library: only what the fixtures use. }
interface
type
  TObject = class
  public
    constructor Create;
    procedure Free;
    destructor Destroy; virtual;
    function ToString: string; virtual;
  end;
implementation
constructor TObject.Create;
begin
end;
procedure TObject.Free;
begin
  if Self <> nil then
    Destroy;
end;
destructor TObject.Destroy;
begin
end;
function TObject.ToString: string;
begin
  Result:= '';
end;
end.
