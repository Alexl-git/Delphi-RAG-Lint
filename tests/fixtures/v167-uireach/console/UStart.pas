unit UStart;

interface

procedure Boot;

implementation

uses
  Vcl.Dialogs;

procedure Boot;
begin
  ShowMessage('boot');
end;

initialization
  Boot;  // REACH ui-call-reachable-in-console-or-service
  ShowMessage('init');  // REACH ui-call-reachable-in-console-or-service
end.
