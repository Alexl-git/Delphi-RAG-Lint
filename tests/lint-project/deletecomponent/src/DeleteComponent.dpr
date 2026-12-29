program DeleteComponent;

uses
  Vcl.Forms,
  uParts in 'uParts.pas',
  uBase in 'uBase.pas' {BaseForm},
  uDerived in 'uDerived.pas' {DerivedForm},
  uOther in 'uOther.pas' {OtherForm};

begin
  Application.CreateForm(TBaseForm, BaseForm);
  Application.CreateForm(TDerivedForm, DerivedForm);
  Application.CreateForm(TOtherForm, OtherForm);
  Application.Run;
end.
