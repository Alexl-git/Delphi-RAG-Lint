unit uQuickOrderForm;

/// <summary>A one-line order for a phone call.</summary>

interface

uses
  Vcl.Forms,
  Vcl.StdCtrls;

type
  /// <summary>Takes an article and a quantity.</summary>
  TfrmQuickOrder = class(TForm)
    lblArticle: TLabel;
    edtArticle: TEdit;
    lblPieces: TLabel;
    edtPieces: TEdit;
    btnOK: TButton;
    btnCancel: TButton;
  end;

implementation

{$R *.dfm}

end.
