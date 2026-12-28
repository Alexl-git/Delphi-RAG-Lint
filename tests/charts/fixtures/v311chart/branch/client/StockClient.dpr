program StockClient;

uses
  Vcl.Forms,
  Pipes.Protocol in '..\shared\Pipes.Protocol.pas',
  uPipeClient in 'uPipeClient.pas',
  uStock in 'uStock.pas' {frmStock};

begin
  Application.Initialize;
  Application.CreateForm(TfrmStock, frmStock);
  Application.Run;
end.