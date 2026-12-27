unit Types;

interface

type
  TReader = class
    procedure Take(ACount: Integer);
  end;

implementation

procedure TReader.Take(ACount: Integer);
begin
  Writeln(ACount);
end;

end.
