// var-param-never-written: 1
unit Main;

{ THeader is a record of Types and is only read; the stranger has another type of the name. }

interface

uses
  Types;

function SizeOfHeader(var pHeader: THeader): Integer;

implementation

function SizeOfHeader(var pHeader: THeader): Integer;
begin
  Result:= pHeader.Size + 1;
end;

end.
