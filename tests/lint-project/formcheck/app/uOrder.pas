unit uOrder;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls;

type
  TOrderForm = class(TForm)
    HitOnForm: TLabel;
    OkFits: TLabel;
    HitButton: TButton;
    BoxPanel: TPanel;
    HitInPanel: TLabel;
    Pages: TPageControl;
    FirstPage: TTabSheet;
    HitOnFirst: TLabel;
    SecondPage: TTabSheet;
    HitOnSecond: TLabel;
  end;

implementation

{$R *.dfm}

end.
