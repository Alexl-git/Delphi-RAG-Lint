// alloc-size-from-data: 1
unit Main;

{ THeader.Size is a number of 32 bits in Types; the header of the stranger has a byte. }

interface

uses
  System.Classes,
  Types;

function ReadBlock(pSource: TStream): TArray<Byte>;

implementation

function ReadBlock(pSource: TStream): TArray<Byte>;
var
  Header: THeader;
begin
  pSource.ReadBuffer(Header, SizeOf(Header));
  SetLength(Result, Header.Size);
  pSource.ReadBuffer(Result, Header.Size);
end;

end.
