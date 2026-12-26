unit uStart;

interface

uses
  System.Rtti, System.Generics.Collections;

implementation

procedure ReadThem(const AMap: TDictionary<string, TValue>; const ANumbers: TDictionary<string, Integer>);
var
  Item: TValue;
  Number: Integer;
begin
  Item:= TValue.Empty;
  AMap.TryGetValue('a', Item);
  Use(Item);
  Number:= -1;
  ANumbers.TryGetValue('a', Number); // HIT
  Use(Number);
end;

end.
