unit dynarr;

interface

implementation

uses
  System.Classes, System.SysUtils, System.Generics.Collections;

function InlineLabels(I: Integer; out pWhy: string): Boolean;
begin
  var Labels:= TArray<string>.Create('explicit path', 'environment variable ' + 'X');
  pWhy:= Labels[I] + ': (not found)';
  Result:= False;
end;

function TypedDynArr: Integer;
var
  L: TArray<Integer>;
begin
  L:= TArray<Integer>.Create(1, 2);
  Result:= L[0] + L[1];
end;

function QualDynArr: string;
var
  L: TArray<string>;
begin
  L:= System.TArray<string>.Create('a');
  Result:= L[0];
end;

function GenericLeak: Integer;
var
  L: TList<Integer>;
begin
  L:= TList<Integer>.Create;
  L.Add(1);
  Result:= L.Count;
end;

procedure TrueLeak;
var
  Obj: TStringList;
begin
  Obj:= TStringList.Create;
  Obj.Add('x');
end;

end.
