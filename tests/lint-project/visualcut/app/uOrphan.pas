unit uOrphan;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, uGone;

type
  TOrphanForm = class(TGoneForm)
    OkFontGone: TLabel;
  end;

var
  OrphanForm: TOrphanForm;

implementation

{$R *.dfm}

end.
