program Demo;

uses
  Vcl.Forms,
  uStyles in 'uStyles.pas' {Styles: TDataModule},
  uStyledForm in 'uStyledForm.pas' {StyledForm};

begin
  // Application.CreateForm(TStyles, Styles);
  Application.CreateForm(TStyledForm, StyledForm);
  Application.Run;
end.
