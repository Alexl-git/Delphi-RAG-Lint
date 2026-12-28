unit uUser;

{ maybe-used-before-assignment: the record comes from the library index. }

interface

uses
  uMaybe;

function First(ACount: Integer): Integer;
function Third(ACount: Integer): Integer;

implementation

function First(ACount: Integer): Integer;
var
  M: TMaybe<Integer>;
  I: Integer;
begin
  Result := 0;
  for I := -1 to ACount do
  begin
    M.Reset;
    if M.IsNull then
      Result := ACount;
  end;
end;

{ started on one way only }
function Third(ACount: Integer): Integer;
var
  M: TMaybe<Integer>;
  Copy: TMaybe<Integer>;
begin
  Result := 0;
  if ACount > 2 then
    M.Reset;
  Copy := M;
  if Copy.IsNull then
    Result := 1;
end;

end.