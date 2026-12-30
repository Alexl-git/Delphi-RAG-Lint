unit uOther;

interface

procedure ShowMain;

implementation

uses
  uMain;

procedure ShowMain;
begin
  MainForm.Code.Text:= 'x';
  MainForm.Show;
end;

end.
