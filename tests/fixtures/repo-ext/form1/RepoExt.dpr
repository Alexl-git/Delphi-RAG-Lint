program RepoExt;

{ 1.65 R3a fixture: one form, each field/column a TRIGGER or a CONTROL of repo-derived-field-editable / repo-handler-orphan. }

uses
  Vcl.Forms,
  uExt in 'uExt.pas' {frmExt};

begin
  Application.Initialize;
  Application.Run;
end.
