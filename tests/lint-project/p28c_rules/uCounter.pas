unit uCounter;

interface

type
  TAction = reference to procedure;

procedure Own(const pNames: TArray<string>);
procedure Reads(const pNames: TArray<string>);

implementation

procedure Own(const pNames: TArray<string>);
var
  Work: TAction;
  I: Integer;
begin
  for I := 0 to High(pNames) do
    Writeln(pNames[I]);
  Work := procedure
    var
      I: Integer;
    begin
      for I := 0 to 3 do
        Writeln(I);
    end;
  Work();
end;

procedure Reads(const pNames: TArray<string>);
var
  I: Integer;
begin
  for I := 0 to High(pNames) do
    Writeln(pNames[I]);
  if I = 5 then // HIT
    Writeln('five');
end;

end.
