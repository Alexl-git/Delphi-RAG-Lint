unit uHidden;

interface

procedure HideBox;

implementation

uses
  uMain;

procedure HideBox;
begin
  MainForm.Box.Hide;
end;

end.
