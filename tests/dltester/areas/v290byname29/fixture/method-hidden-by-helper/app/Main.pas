// used-before-assignment: 1
unit Main;

{ a helper for TReader in the stranger has another Take }

interface

uses
  Types;

procedure Show(AReader: TReader);

implementation

procedure Show(AReader: TReader);
var
  Count: Integer;
begin
  AReader.Take(Count);
end;

end.
