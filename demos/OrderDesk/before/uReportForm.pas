unit uReportForm;

/// <summary>Window that shows the sales report, and printing of its lines.</summary>

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.Dialogs;

type
  /// <summary>Shows report lines; can save them to a file.</summary>
  TfrmReport = class(TForm)
    memReport: TMemo;
    btnSaveReport: TButton;
    btnClose: TButton;
    dlgSave: TSaveDialog;
    procedure btnSaveReportClick(Sender: TObject);
  public
    /// <summary>Shows the report until the user closes the window.</summary>
    /// <param name="AOwner">Parent form.</param>
    /// <param name="ALines">The report; not changed.</param>
    class procedure Execute(AOwner: TComponent; ALines: TStrings);
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils;

class procedure TfrmReport.Execute(AOwner: TComponent; ALines: TStrings);
var
  Window: TfrmReport;
begin
  Window := TfrmReport.Create(AOwner);
  try
    Window.memReport.Lines.Assign(ALines);
    Window.ShowModal;
  finally
    Window.Free;
  end;
end;

procedure TfrmReport.btnSaveReportClick(Sender: TObject);
begin
  if dlgSave.Execute then
    memReport.Lines.SaveToFile(dlgSave.FileName, TEncoding.UTF8);
end;

end.
