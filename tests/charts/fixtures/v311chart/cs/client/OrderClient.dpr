program OrderClient;

uses
  Vcl.Forms,
  Pipes.Protocol in '..\shared\Pipes.Protocol.pas',
  uPipeClient in 'uPipeClient.pas',
  uOrders in 'uOrders.pas' {frmOrders},
  uParts in 'uParts.pas' {frmParts};

begin
  Application.Initialize;
  Application.CreateForm(TfrmOrders, frmOrders);
  Application.CreateForm(TfrmParts, frmParts);
  Application.Run;
end.
