unit uOwnCommand;

{ taint-command-injection: an error whoever gave the value (PREC28-B). }

interface

procedure StartNamed;
procedure OpenPicked;
procedure StartTyped;
procedure StartEither(AFirst: Boolean);

implementation

uses
  Winapi.Windows, Winapi.ShellAPI, Vcl.StdCtrls, Vcl.Dialogs;

var
  Edit1: TEdit;
  OpenDialog1: TOpenDialog;

procedure StartNamed;
begin
  ShellExecute(0, 'open', PChar(ParamStr(1)), nil, nil, SW_SHOWNORMAL); // HIT error
end;

procedure OpenPicked;
begin
  ShellExecute(0, 'open', PChar(OpenDialog1.FileName), nil, nil, SW_SHOWNORMAL); // HIT error
end;

procedure StartTyped;
begin
  ShellExecute(0, 'open', PChar(Edit1.Text), nil, nil, SW_SHOWNORMAL); // HIT error
end;

procedure StartEither(AFirst: Boolean);
var
  Target: string;
begin
  if AFirst then
    Target := ParamStr(1)
  else
    Target := Edit1.Text;
  ShellExecute(0, 'open', PChar(Target), nil, nil, SW_SHOWNORMAL); // HIT error
end;

end.
