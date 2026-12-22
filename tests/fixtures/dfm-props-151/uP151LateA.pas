unit uP151LateA;
interface
procedure ShowLate;
procedure ShowLate2;
implementation
uses uP151Late, uP151Late2;
procedure ShowLate;
begin
  TfrmP151Late.Create(nil).ShowModal;
end;
procedure ShowLate2;
begin
  TfrmP151Late2.Create(nil).ShowModal;
end;
end.
