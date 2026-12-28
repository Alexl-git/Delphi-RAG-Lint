unit uOwn;

interface

function FileOpen(const AName: string; AMode: Integer): Integer;

implementation

function FileOpen(const AName: string; AMode: Integer): Integer;
begin
  Result := Length(AName) + AMode;
end;

end.
