unit Stranger;

interface

type
  TPrinter = class
    procedure Print(ACount: Integer);
  end;

implementation

procedure TPrinter.Print(ACount: Integer);
begin
  Writeln(ACount);
end;

end.
