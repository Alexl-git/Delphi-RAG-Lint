program DfmUnused;

{ 1.67 RC-G4 fixture (PLAN-RULES-167 G4.4 dfm-component-unused). The runner indexes a COPY of this folder into a
  scratch DB and runs lint-all on it; `FIRE` in the comment of a .pas field marks the object that must report. }

uses
  Vcl.Forms,
  uDfm in 'uDfm.pas' {frmDfm},
  uDm in 'uDm.pas' {dmData: TDataModule};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TdmData, dmData);
  Application.CreateForm(TfrmDfm, frmDfm);
  Application.Run;
end.
