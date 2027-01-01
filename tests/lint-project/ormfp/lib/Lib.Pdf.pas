unit Lib.Pdf;

interface

type
  TPdfDocument = class(TObject)
  public
    procedure SaveToFile(const pPath: string);
  end;

  TPdfCustomViewer = class(TObject)
  private
    FDocument: TPdfDocument;
  public
    property Document: TPdfDocument read FDocument;
  end;

  TPdfViewer = class(TPdfCustomViewer)
  end;

implementation

procedure TPdfDocument.SaveToFile(const pPath: string);
begin
end;

end.
