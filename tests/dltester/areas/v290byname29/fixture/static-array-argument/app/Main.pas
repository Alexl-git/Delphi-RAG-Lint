// maybe-used-before-assignment: 0
unit Main;

{ TBuffer is a static array in Types and a number in the stranger }

interface

uses
  Types;

procedure Show(AReader: TReader);

implementation

procedure Show(AReader: TReader);
var
  Buffer: TBuffer;
begin
  AReader.Take(Buffer);
end;

end.
