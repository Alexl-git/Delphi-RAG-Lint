unit uIndexes;

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections;

implementation

function Has(AList: TStrings; const S: string): Boolean;
begin
  Result := AList.IndexOf(S) > 0; // HIT
end;

function HasNot(AList: TList<Integer>; AValue: Integer): Boolean;
begin
  Result := 1 > AList.IndexOf(AValue); // HIT
end;

function HasName(const S: string): Boolean;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    Result := not (L.IndexOfName(S) <= 0); // HIT
  finally
    L.Free;
  end;
end;

function Right(AList: TStrings; const S: string): Boolean;
begin
  Result := (AList.IndexOf(S) >= 0) and (AList.IndexOf(S) <> 0) and not (AList.IndexOf(S) < 0);
end;

{ for a text > 0 can mean "not at the start" }
function InText(const S: string): Boolean;
begin
  Result := S.IndexOf('.') > 0;
end;

end.
