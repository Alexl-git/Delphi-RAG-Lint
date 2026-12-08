unit uRoot;

{ G4.1 fixture form. Input controls directly on the form root FIRE (see the .dfm; a DevExpress editor too); the same
  classes inside a panel, and buttons / labels on the root (TcxLabel derives from TcxCustomEdit), stay silent. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, cxLabel, cxTextEdit;

type
  TfrmRoot = class(TForm)
    Edit1: TEdit;
    Memo1: TMemo;
    ComboBox1: TComboBox;
    CheckBox1: TCheckBox;
    Button1: TButton;
    Label1: TLabel;
    Panel1: TPanel;
    Edit2: TEdit;
    CheckBox2: TCheckBox;
    cxTextEdit1: TcxTextEdit;
    cxLabel1: TcxLabel;
  end;

var
  frmRoot: TfrmRoot;

implementation

{$R *.dfm}

end.
