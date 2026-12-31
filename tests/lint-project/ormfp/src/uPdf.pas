unit uPdf;

interface

uses
  Lib.Lines, Lib.Pdf;

type
  TPrinter = class(TObject)
  private
    FViewer: TPdfViewer;
    FMemo: TMemo;
  public
    procedure Save(const pPath: string);
  end;

implementation

procedure TPrinter.Save(const pPath: string);
begin
  FViewer.Document.SaveToFile(pPath);
  FMemo.Lines.SaveToFile(pPath); // HIT default-encoding-io
end;

end.
