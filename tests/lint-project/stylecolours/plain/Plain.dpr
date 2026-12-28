program Plain;

uses
  Vcl.Forms,
  uLook in 'uLook.pas',
  uView in 'uView.pas' {ViewForm};

var
  ViewForm: TViewForm;

begin
  ApplyLook;
  Application.CreateForm(TViewForm, ViewForm);
end.
