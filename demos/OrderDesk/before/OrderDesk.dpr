program OrderDesk;

uses
  Vcl.Forms,
  uCustomers in 'uCustomers.pas',
  uPricing in 'uPricing.pas',
  uOrders in 'uOrders.pas',
  uSettings in 'uSettings.pas',
  uStore in 'uStore.pas',
  uReport in 'uReport.pas',
  uExport in 'uExport.pas',
  uMainForm in 'uMainForm.pas' {frmMain},
  uCustomerForm in 'uCustomerForm.pas' {frmCustomer},
  uOrderForm in 'uOrderForm.pas' {frmOrder},
  uSettingsForm in 'uSettingsForm.pas' {frmSettings},
  uReportForm in 'uReportForm.pas' {frmReport},
  uQuickOrderForm in 'uQuickOrderForm.pas' {frmQuickOrder};

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
