unit uGuiWrite;
interface
uses Vcl.Forms;
type
  TLog = class
    procedure Write(const AText: string); // OK writeln-in-gui-app
    procedure Pair(const AText: string);
  end;
  TFileLog = class(TLog)
    procedure Twice(const AText: string);
  end;
procedure Report(const AText: string);
implementation
procedure TLog.Write(const AText: string);
begin
end;
procedure Report(const AText: string);
begin
  Writeln(AText); // HIT writeln-in-gui-app
end;
procedure TLog.Pair(const AText: string);
begin
  Write(AText); // OK writeln-in-gui-app
end;
procedure TFileLog.Twice(const AText: string);
begin
  Write(AText); // OK writeln-in-gui-app
  Writeln(AText); // HIT writeln-in-gui-app
end;
end.