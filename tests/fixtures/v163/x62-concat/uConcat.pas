unit uConcat;

interface

function BuildSql(const ATable, AWhere: string): string;
function BuildKey(const T, W: string): string;
function NoLiteral(const A, B: string): string;

implementation

function Format(const AFmt: string; const AArgs: array of const): string;
begin
  Result := AFmt;
end;

function BuildSql(const ATable, AWhere: string): string;
begin
  Result := 'SELECT * FROM ' + ATable + ' WHERE ' + (AWhere);
end;

function BuildKey(const T, W: string): string;
begin
  Result := Format('TABLE=%s;WHERE=%s', [T, W]);
end;

function NoLiteral(const A, B: string): string;
begin
  Result := A + B;
end;

end.
