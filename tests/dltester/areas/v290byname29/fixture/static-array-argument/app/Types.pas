unit Types;

interface

type
  TBuffer = array[0..9] of Byte;
  TReader = class
    procedure Take(ABuffer: TBuffer);
  end;

implementation

procedure TReader.Take(ABuffer: TBuffer);
begin
end;

end.
