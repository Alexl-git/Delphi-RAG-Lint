unit System.Generics.Collections;
{ A small stand-in for the library: only what the fixtures use. }
interface
type
  TDictionary<K, V> = class
  private
    FCount: Integer;
    FKeys: TArray<K>;
    FValues: TArray<V>;
    function GetItem(const AKey: K): V;
    procedure SetItem(const AKey: K; const AValue: V);
  protected
    function Same(const A, B: K): Boolean; virtual;
  public
    function TryGetValue(const AKey: K; var AValue: V): Boolean;
    function ContainsKey(const AKey: K): Boolean;
    procedure Add(const AKey: K; const AValue: V);
    procedure AddOrSetValue(const AKey: K; const AValue: V);
    property Items[const AKey: K]: V read GetItem write SetItem; default;
  end;
implementation
function TDictionary<K, V>.Same(const A, B: K): Boolean;
begin
  Result:= False;
end;
function TDictionary<K, V>.TryGetValue(const AKey: K; var AValue: V): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to FCount - 1 do
    if Same(FKeys[I], AKey) then
    begin
      AValue:= FValues[I];
      Result:= True;
    end;
end;
function TDictionary<K, V>.ContainsKey(const AKey: K): Boolean;
begin
  Result:= (FCount > 0) and Same(FKeys[0], AKey);
end;
procedure TDictionary<K, V>.Add(const AKey: K; const AValue: V);
begin
  FCount:= FCount + 1;
  FKeys:= FKeys + [AKey];
  FValues:= FValues + [AValue];
end;
procedure TDictionary<K, V>.AddOrSetValue(const AKey: K; const AValue: V);
begin
  Add(AKey, AValue);
end;
function TDictionary<K, V>.GetItem(const AKey: K): V;
begin
  TryGetValue(AKey, Result);
end;
procedure TDictionary<K, V>.SetItem(const AKey: K; const AValue: V);
begin
  Add(AKey, AValue);
end;
end.
