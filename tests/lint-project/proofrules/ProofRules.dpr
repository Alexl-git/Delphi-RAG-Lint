program ProofRules;

uses
  Vcl.Forms,
  uShapes in 'uShapes.pas',
  uOrderBase in 'uOrderBase.pas',
  uOrder in 'uOrder.pas',
  uCallback in 'uCallback.pas',
  uGridForm in 'uGridForm.pas' {GridForm};

begin
  Application.CreateForm(TGridForm, GridForm);
  Application.Run;
end.
