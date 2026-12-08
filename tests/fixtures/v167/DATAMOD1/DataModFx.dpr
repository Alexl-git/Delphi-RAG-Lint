program DataModFx;

uses
  Vcl.Forms,
  DmMain in 'DmMain.pas' {dmMain: TDataModule},
  DmOther in 'DmOther.pas' {dmOther: TDataModule},
  FrmCust in 'FrmCust.pas' {frmCust},
  FrmOther in 'FrmOther.pas' {frmOther};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TdmMain, dmMain);
  Application.CreateForm(TfrmCust, frmCust);
  Application.Run;
end.
