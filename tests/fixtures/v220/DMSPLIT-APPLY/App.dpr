program App;

{ D08 fixture: datamodule split --apply. A console program so the compile gate builds it without a form running;
  the auto-create list is the one the split extends (the new module right after DmFat). }

{$APPTYPE CONSOLE}

uses
  Vcl.Forms,
  uDmFat in 'uDmFat.pas' {DmFat: TDataModule},
  uFrmCust in 'uFrmCust.pas' {FrmCust},
  uFrmOrder in 'uFrmOrder.pas' {FrmOrder},
  uFrmReport in 'uFrmReport.pas' {FrmReport},
  uFrmBin in 'uFrmBin.pas' {FrmBin};

begin
  Application.Initialize;
  Application.CreateForm(TDmFat, DmFat);
  Application.CreateForm(TFrmCust, FrmCust);
  Application.CreateForm(TFrmOrder, FrmOrder);
  Application.CreateForm(TFrmReport, FrmReport);
  Application.CreateForm(TFrmBin, FrmBin);
end.