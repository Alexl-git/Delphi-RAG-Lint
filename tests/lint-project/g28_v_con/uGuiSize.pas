unit uGuiSize;
interface
uses System.Classes, Vcl.Forms;
procedure Report(const AValue: Int64);
implementation
procedure Report(const AValue: Int64);
begin
  Writeln('size: ', SizeOf(AValue)); // HIT writeln-in-gui-app
  Writeln(AValue); // HIT writeln-in-gui-app
end;
procedure Save(AStream: TStream; const AText: string; ACount: Integer);
begin
  with AStream do
    Write(PWideChar(AText)^, ACount); // OK writeln-in-gui-app
end;
end.