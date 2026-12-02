program RepoLook;

{ 1.64 R2 fixture: one form of lookup fields, each a TRIGGER or a CONTROL of repo-lookup-keyfields-drift / repo-lookup-dataset-missing. }

uses
  Vcl.Forms,
  uLook in 'uLook.pas' {frmLook};

begin
  Application.Initialize;
  Application.Run;
end.
