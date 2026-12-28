program TagBook;

uses
  Vcl.Forms,
  System.SysUtils in 'System.SysUtils.pas',
  uTags in 'uTags.pas' {frmTags};

begin
  Application.Initialize;
  Application.CreateForm(TfrmTags, frmTags);
  Application.Run;
end.
