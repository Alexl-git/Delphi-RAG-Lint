unit uPairs;

interface

uses
  System.Classes, System.Generics.Collections;

procedure FreesValues;
procedure KeepsValues;

implementation

procedure FreesValues;
var
  Lists: TDictionary<string, TStringList>;
  Pair: TPair<string, TStringList>;
begin
  Lists := TDictionary<string, TStringList>.Create;
  try
    Lists.Add('a', TStringList.Create);
    for Pair in Lists do
      Pair.Value.Free;
  finally
    Lists.Free;
  end;
end;

procedure KeepsValues;
var
  Lists: TDictionary<string, TStringList>;
begin
  Lists := TDictionary<string, TStringList>.Create;
  try
    Lists.Add('a', TStringList.Create); // HIT
    Writeln(Lists.Count);
  finally
    Lists.Free;
  end;
end;

end.
