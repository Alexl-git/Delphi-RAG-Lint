unit uAncestor;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, cxLabel;

type
  TAncestorForm = class(TForm)
    PanelBase: TPanel;
    HitBase: TcxLabel;
  end;

var
  AncestorForm: TAncestorForm;

implementation

{$R *.dfm}

end.
