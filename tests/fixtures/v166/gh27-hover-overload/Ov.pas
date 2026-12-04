unit Ov;
interface
procedure Put(A: Integer; const S: string); overload;
procedure Put(L: TObject; S: string); overload;
function Twice(X: Integer): Integer;
implementation
procedure Put(A: Integer; const S: string);
begin
end;
procedure Put(L: TObject; S: string);
begin
end;
function Twice(X: Integer): Integer;
begin
  Result := X * 2;
end;
end.