program NoUiApp;

{ form-no-ui-path fixture (1.64 NOUI). TRIGGER: frmOrphanN (no caller at all), frmOrphan2N (opened only
  by the orphan), frmTypeOnlyN (named only as a type: parameter, is-test, generic argument).
  CONTROL (must stay silent): frmMainN (root), frmMenuChildN (menu item), frmPopupN (popupForms in
  _D-RAG\drag-lint-project.json), frmSliderN (class array indexed by a track-bar position),
  frmByNameN (FindClass by name), frmContainerN (Spring4D RegisterType / Resolve), frmTimerN (shown
  from a timer: handler-only, not this rule), frmSplashN (created and shown here in the .dpr). }

uses
  Vcl.Forms,
  uMainN in 'uMainN.pas' {frmMainN},
  uMenuChildN in 'uMenuChildN.pas' {frmMenuChildN},
  uOrphanN in 'uOrphanN.pas' {frmOrphanN},
  uOrphan2N in 'uOrphan2N.pas' {frmOrphan2N},
  uPopupN in 'uPopupN.pas' {frmPopupN},
  uSliderN in 'uSliderN.pas' {frmSliderN},
  uByNameN in 'uByNameN.pas' {frmByNameN},
  uContainerN in 'uContainerN.pas' {frmContainerN},
  uTimerN in 'uTimerN.pas' {frmTimerN},
  uSplashN in 'uSplashN.pas' {frmSplashN},
  uTypeOnlyN in 'uTypeOnlyN.pas' {frmTypeOnlyN};

begin
  Application.Initialize;
  frmSplashN:= TfrmSplashN.Create(nil);
  frmSplashN.Show;
  Application.CreateForm(TfrmMainN, frmMainN);
  Application.Run;
end.
