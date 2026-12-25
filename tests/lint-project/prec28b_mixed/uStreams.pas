unit uStreams;

{ stream-read-result-ignored: a write to a memory stream is never short; an offset overload counts too (PREC28-B). }

interface

uses
  System.Classes, System.SysUtils;

procedure Save(AFile: TStream; AMem: TMemoryStream; const AData: TBytes);

implementation

procedure Save(AFile: TStream; AMem: TMemoryStream; const AData: TBytes);
var
  Size: Integer;
begin
  Size:= Length(AData);
  AMem.Write(Size, SizeOf(Size));
  AFile.Write(Size, SizeOf(Size)); // HIT
  AMem.Read(Size, SizeOf(Size)); // HIT
end;

end.