unit uDict;
interface
uses System.SysUtils, System.Generics.Collections;
type
  TBook = class
  private
    FMap: TDictionary<string, Integer>;
    procedure Prepare(const AName: string);
    procedure Ensure(const AName: string);
  public
    function Lookup(const AName: string): Integer;
    function Sure(const AName: string): Integer;
  end;
implementation
procedure TBook.Prepare(const AName: string);
begin
  if AName <> '' then
    FMap.Add(UpperCase(AName), 1);
end;
function TBook.Lookup(const AName: string): Integer;
begin
  Prepare(AName);
  Result := FMap[AName] + 1; // HIT dictionary-get-without-check
end;
procedure TBook.Ensure(const AName: string);
begin
  if not FMap.ContainsKey(AName) then
  begin
    FMap.Add(AName, 1);
  end;
end;
function TBook.Sure(const AName: string): Integer;
begin
  Ensure(AName);
  Result := FMap[AName] + 1; // OK dictionary-get-without-check
end;
end.