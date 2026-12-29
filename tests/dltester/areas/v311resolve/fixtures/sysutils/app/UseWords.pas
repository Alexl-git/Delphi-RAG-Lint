unit UseWords;

interface

uses
  System.SysUtils;

procedure Go(const AText: string);

implementation

procedure Go(const AText: string);
var
  S: string;
begin
  for var OfCall in TEncoding.UTF8.GetString(1).Split('|') do
    S:= OfCall.Trim;
  for var OfText in AText.Split('|') do
    S:= OfText.Trim;
  for var Code in TEncoding.UTF8.GetString(1).Codes do
    if Code = 1 then S:= '';
  var Whole:= TEncoding.UTF8.GetString(1).Split('|');
  if Whole = nil then S:= '';
end;

end.
