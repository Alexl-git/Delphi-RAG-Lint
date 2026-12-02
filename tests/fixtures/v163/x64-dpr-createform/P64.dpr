program P64;

uses
  Vcl.Forms,
  uMain64 in 'uMain64.pas',
  uData64 in 'uData64.pas',
  uOther64 in 'uOther64.pas';

begin
  Application.Initialize;
  Application.CreateForm(TMainForm64, MainForm64);
  Application.CreateForm(TData64, Data64);
  Application.CreateForm(TOther64, Other64);
  Application.Run;
end.
