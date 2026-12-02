program LookupV163;

{ drag-lint 1.63 LK-PROOF fixture: the 1.63 facts (X6-1 .. X6-6) the lookup resolver consumes, each case with
  its negative twin. CreateForm order: dmA, dmC before the form, dmB after it (ranking key K5). }

uses
  Vcl.Forms,
  dmA in 'data\dmA.pas' {dmA: TDataModule},
  dmB in 'data\dmB.pas' {dmB: TDataModule},
  dmC in 'data\dmC.pas' {dmC: TDataModule},
  uLoad in 'forms\uLoad.pas',
  uOrders in 'forms\uOrders.pas' {Orders};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TdmA, dmA);
  Application.CreateForm(TdmC, dmC);
  Application.CreateForm(TOrders, Orders);
  Application.CreateForm(TdmB, dmB);
  Application.Run;
end.
