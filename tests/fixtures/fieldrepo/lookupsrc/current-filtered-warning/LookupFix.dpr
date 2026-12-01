program LookupFix;

{ drag-lint 1.62 LOOKUP-LINT fixture: a lookup field whose current dataset (qryLocal) is filtered in code. }

uses
  Vcl.Forms,
  uOrders in 'forms\uOrders.pas' {Orders};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TOrders, Orders);
  Application.Run;
end.
