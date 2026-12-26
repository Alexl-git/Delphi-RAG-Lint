unit uGuiSize;
interface
uses Vcl.Forms;
procedure Report(const AValue: Int64);
implementation
procedure Report(const AValue: Int64);
begin
  Writeln('size: ', SizeOf(AValue)); // HIT writeln-in-gui-app
  Writeln(AValue); // HIT writeln-in-gui-app
end;
end.