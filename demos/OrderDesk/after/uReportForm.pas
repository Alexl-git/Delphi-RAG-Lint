unit uReportForm;

/// <summary>Window that shows the sales report, and printing of its lines.</summary>

interface

uses
  System.Classes,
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

/// <summary>Prints text lines on the default printer, one page after the other.</summary>
/// <param name="ALines">The lines.</param>
procedure PrintLines(ALines: TStrings);

implementation

{$R *.dfm}

uses
  System.SysUtils,
  Vcl.Printers;

procedure PrintLines(ALines: TStrings);
const
  Margin = 200;
var
  Top, LineHeight: Integer;
begin
  Printer.BeginDoc;
  try
    LineHeight := Printer.Canvas.TextHeight('Ag');
    Top := Margin;
    for var Line in ALines do
    begin
      if Top + LineHeight > Printer.PageHeight - Margin then
      begin
        Printer.NewPage;
        Top := Margin;
      end;
      Printer.Canvas.TextOut(Margin, Top, Line);
      Inc(Top, LineHeight);
    end;
  finally
    Printer.EndDoc;
  end;
end;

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
