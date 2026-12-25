unit RunCtor5;

interface

type
  TCtor5 = class
    class constructor Create;
    class function Five: Integer; static;
  end;

implementation

class constructor TCtor5.Create;
begin
  Writeln('class constructor 5');
end;

class function TCtor5.Five: Integer;
begin
  Result:= 5;
end;

end.
