unit uCalla;

interface

procedure Calla;

implementation

procedure Shared; forward;

procedure Shared;
begin
end;

procedure Calla;
begin
  Shared;
end;

end.
