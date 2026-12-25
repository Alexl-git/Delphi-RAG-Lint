program LifeDemo;

uses
  Forms,
  uShell in 'uShell.pas' {frmShell},
  uDialog in 'uDialog.pas' {frmDialog},
  uDialogEx in 'uDialogEx.pas' {frmDialogEx},
  uPlain in 'uPlain.pas' {frmPlain},
  uData in 'uData.pas' {dmData: TDataModule},
  uFields in 'uFields.pas' {frmFields},
  uWorker in 'uWorker.pas',
  uLog in 'uLog.pas';

{$R *.RES}

begin
  Application.Initialize;
  Application.CreateForm(TfrmShell, frmShell);
  Application.CreateForm(TdmData, dmData);
  Application.Run;
end.
