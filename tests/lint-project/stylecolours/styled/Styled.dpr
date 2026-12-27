program Styled;

uses
  Vcl.Forms,
  uStyled in 'uStyled.pas' {StyledForm},
  uPaint in 'uPaint.pas';

var
  StyledForm: TStyledForm;

begin
  Application.CreateForm(TStyledForm, StyledForm);
end.
