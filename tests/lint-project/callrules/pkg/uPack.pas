unit uPack;

{ A unit of a package: what its interface section shows has users that this index does not know. }

interface

function Shown: Boolean;

implementation

function Hidden: Boolean; // HIT
begin
  Result := True;
end;

function Shown: Boolean;
begin
  Hidden;
  Result := True;
end;

procedure Work;
begin
  Shown;
end;

initialization
  Work;

end.