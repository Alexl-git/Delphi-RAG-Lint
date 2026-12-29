unit uOther;

interface

procedure LookFromOutside;

implementation

uses
  System.Classes, uMain, uChild;

procedure LookFromOutside;
begin
  MainForm.FindComponent('OkCaption').Free;
  MainForm.FindComponent('HitFromOutside').Free;
  ChildForm.FindComponent('OkBevel').Free;
  TMainForm(ChildForm.Owner).FindComponent('OkCastNotFollowed').Free;
end;

end.
