program FlowDemo;

uses
  Forms,
  uMain in 'uMain.pas' {frmMain},
  uFolders in 'uFolders.pas' {frmFolders},
  uStats in 'uStats.pas' {frmStats},
  uOrders in 'uOrders.pas' {frmOrders},
  uLinks in 'uLinks.pas' {frmLinks},
  uWork in 'uWork.pas';

{$R *.RES}

begin
  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.CreateForm(TfrmFolders, frmFolders);
  Application.CreateForm(TfrmOrders, frmOrders);
  Application.CreateForm(TfrmLinks, frmLinks);
  Application.Run;
end.
