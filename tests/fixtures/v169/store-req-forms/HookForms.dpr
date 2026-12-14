program HookForms;

{ STORE-REQ forms-csv v12 fixture: forms launched through procedure-variable hooks.
  frmHkEd  -- hook HkEditHook assigned ONCE (uHk.Editors, unit-qualified), reset to nil in
              finalization: PROVED through the hook.
  frmHkVw  -- hook HkViewHook assigned TWICE (uHk.Editors and uHk.Other): UNPROVED,
              "hook HkViewHook assigned 2 times". }

uses
  Vcl.Forms,
  uHk.Main in 'uHk.Main.pas' {frmHkMain},
  uHk.Plan in 'uHk.Plan.pas',
  uHk.Editors in 'uHk.Editors.pas',
  uHk.Other in 'uHk.Other.pas',
  uHk.Ed in 'uHk.Ed.pas' {frmHkEd},
  uHk.Vw in 'uHk.Vw.pas' {frmHkVw};

begin
  Application.Initialize;
  Application.CreateForm(TfrmHkMain, frmHkMain);
  Application.Run;
end.