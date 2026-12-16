program ViewEventsLoad;

{ Loads the descendant form the way an application does and runs OnGetDisplayText of each column on the text `x`. Built by
  build\_build_fieldrepo_viewevents_form_local.bat (it compiles ViewEventsLoad.dpr of the folder given). }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, FireDAC.Stan.Def, FireDAC.Stan.Async,
  FireDAC.DApt, FireDAC.VCLUI.Wait, cxGridCustomTableView, cxGridDBTableView,
  uInhBase in 'uInhBase.pas',
  uInhChild in 'uInhChild.pas';

var
  GForm: TfrmInhChild;

procedure Show(const pName: string; pColumn: TcxGridDBColumn);
var
  VText: string;
begin
  VText := 'x';
  if Assigned(pColumn.OnGetDisplayText) then
    pColumn.OnGetDisplayText(pColumn, nil, VText);
  Writeln(pName, '=', VText);
end;

begin
  try
    GForm := TfrmInhChild.Create(nil);
    try
      Show('qty', GForm.tvOrdersQTY);
      Show('note', GForm.tvOrdersNOTE);
      Show('total', GForm.tvOrdersTOTAL);
      Writeln('calls=', GForm.Calls);
      Writeln('LOADED');
    finally
      GForm.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('FAILED ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
