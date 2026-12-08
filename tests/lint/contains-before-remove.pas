unit ContainsBeforeRemove;

interface

implementation

uses
  System.Generics.Collections;

type
  TMyRegistry = class
    function ContainsKey(const K: string): Boolean;
    procedure Remove(const K: string);
  end;

function TMyRegistry.ContainsKey(const K: string): Boolean;
begin
  Result := K <> '';
end;

procedure TMyRegistry.Remove(const K: string);
begin
  if K = '' then raise EListError.Create('missing');
end;

function NextKey: string;
begin
  Result := 'n';
end;

procedure Bad(const K: string);
var
  D: TDictionary<string, Integer>;
begin
  D := TDictionary<string, Integer>.Create;
  try
    if D.ContainsKey(K) then D.Remove(K);
    if D.ContainsKey('lit') then
    begin
      D.Remove('lit');
    end;
    if D.ContainsKey(NextKey) then D.Remove(NextKey);
    if D.ContainsKey(K + 'x') then D.Remove(K + 'x');
  finally
    D.Free;
  end;
end;

procedure Good(const K: string);
var
  D: TDictionary<string, Integer>;
  R: TMyRegistry;
  N: Integer;
begin
  D := TDictionary<string, Integer>.Create;
  R := TMyRegistry.Create;
  N := 0;
  try
    D.Remove(K);
    if D.ContainsKey(K) then
    begin
      D.Remove(K);
      Inc(N);
    end;
    if D.ContainsKey(K) then D.Remove(K) else Inc(N);
    if R.ContainsKey(K) then R.Remove(K);
    if not D.ContainsKey(K) then D.Remove(K);
    if D.ContainsKey(K) then D.Remove('other');
  finally
    R.Free;
    D.Free;
  end;
end;

end.