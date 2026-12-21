program App;

uses
  Vcl.Forms,
  uDmFat in 'uDmFat.pas' {DmFat: TDataModule},
  uDmShared in 'uDmShared.pas' {DmShared: TDataModule},
  uDmCross in 'uDmCross.pas' {DmCross: TDataModule},
  uDmBase in 'uDmBase.pas' {DmBase: TDataModule},
  uDmChild in 'uDmChild.pas' {DmChild: TDataModule},
  uDmCalls in 'uDmCalls.pas' {DmCalls: TDataModule},
  uFrmCust in 'uFrmCust.pas' {FrmCust},
  uFrmOrder in 'uFrmOrder.pas' {FrmOrder},
  uFrmReport in 'uFrmReport.pas' {FrmReport};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TDmFat, DmFat);
  Application.CreateForm(TDmShared, DmShared);
  Application.CreateForm(TDmCross, DmCross);
  Application.CreateForm(TDmChild, DmChild);
  Application.CreateForm(TDmCalls, DmCalls);
  Application.CreateForm(TFrmCust, FrmCust);
  Application.CreateForm(TFrmOrder, FrmOrder);
  Application.CreateForm(TFrmReport, FrmReport);
  Application.Run;
end.
