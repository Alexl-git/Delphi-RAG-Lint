program App;

uses
  Vcl.Forms,
  uDmRoot in 'uDmRoot.pas' {DmRoot: TDataModule},
  uDmSub in 'uDmSub.pas' {DmSub: TDataModule},
  uDmLone in 'uDmLone.pas' {DmLone: TDataModule},
  uFrmA in 'uFrmA.pas' {FrmA},
  uFrmB in 'uFrmB.pas' {FrmB};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TDmRoot, DmRoot);
  Application.CreateForm(TDmSub, DmSub);
  Application.CreateForm(TDmLone, DmLone);
  Application.CreateForm(TFrmA, FrmA);
  Application.CreateForm(TFrmB, FrmB);
  Application.Run;
end.