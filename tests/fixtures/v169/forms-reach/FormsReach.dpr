program FormsReach;

uses
  Vcl.Forms,
  FR.Main in 'FR.Main.pas' {frmMain},
  FR.Auto in 'FR.Auto.pas' {frmAuto},
  FR.Direct in 'FR.Direct.pas' {frmDirect},
  FR.Report in 'FR.Report.pas' {frmReport},
  FR.Meta in 'FR.Meta.pas' {frmMeta},
  FR.Factory in 'FR.Factory.pas';

begin
  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.CreateForm(TfrmAuto, frmAuto);
  Application.Run;
end.