program OrderBook;

uses
  Vcl.Forms,
  uOrders in 'uOrders.pas' {frmOrders},
  uParts in 'uParts.pas' {frmParts};

begin
  Application.Initialize;
  Application.CreateForm(TfrmOrders, frmOrders);
  Application.CreateForm(TfrmParts, frmParts);
  Application.Run;
end.
