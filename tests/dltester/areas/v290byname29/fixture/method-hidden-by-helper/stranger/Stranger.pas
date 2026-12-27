unit Stranger;

interface

uses
  Types;

type
  TReaderHelper = class helper for TReader
    procedure Take(var ACount: Integer);
  end;

implementation

procedure TReaderHelper.Take(var ACount: Integer);
begin
  ACount:= 1;
end;

end.
