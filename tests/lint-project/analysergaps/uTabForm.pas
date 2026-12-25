unit uTabForm;

{ dfm-tab-order-not-visual: the form file holds the cases. }

interface

uses
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TTabForm = class(TForm)
    pnlColumn: TPanel;
    pnlRow: TPanel;
    pnlTwoColumns: TPanel;
    pnlSilent: TPanel;
  end;

implementation

{$R *.dfm}

end.
