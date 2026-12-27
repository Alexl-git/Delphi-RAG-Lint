unit UseHlp;
interface
uses
  System.SysUtils, Hlp;
procedure Run;
implementation
procedure Run;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  var P: TPoint3:= Default(TPoint3);
  B.Append('text');
  B.Append(12);
  B.Append('a').Append('b');
  B.Append(P);
end;
end.
