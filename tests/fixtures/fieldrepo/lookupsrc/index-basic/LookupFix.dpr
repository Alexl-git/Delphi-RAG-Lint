program LookupFix;

{ drag-lint 1.62 LOOKUP-RES fixture: the index facts of the lookup resolver (T0 + TIndexLookupFacts runner). }

uses
  Vcl.Forms,
  dmMain in 'data\dmMain.pas' {dmMain: TDataModule},
  uOrders in 'forms\uOrders.pas' {Orders};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TdmMain, dmMain);
  Application.CreateForm(TOrders, Orders);
  Application.Run;
end.