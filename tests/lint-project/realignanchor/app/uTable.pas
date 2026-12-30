unit uTable;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, cxLabel;

type
  TTableForm = class(TForm)
    Docked: TPanel;
    RowA: TPanel;
    ActA: TcxLabel;
    NameA: TcxLabel;
    TextA: TcxLabel;
    RowB: TPanel;
    ActB: TcxLabel;
    HitB: TcxLabel;
    TextB: TcxLabel;
    RowC: TPanel;
    ActC: TcxLabel;
    NameC: TcxLabel;
    TextC: TcxLabel;
    RowD: TPanel;
    ActD: TcxLabel;
    NameD: TcxLabel;
    TextD: TcxLabel;
    Loose: TPanel;
    FreeA: TPanel;
    LabA: TcxLabel;
    EdA: TEdit;
    FeA: TEdit;
    FreeB: TPanel;
    HitLoose: TcxLabel;
    EdB: TEdit;
    FeB: TEdit;
    FreeC: TPanel;
    LabC: TcxLabel;
    EdC: TEdit;
    FeC: TEdit;
    Odd: TPanel;
    RowOA: TPanel;
    ActOA: TcxLabel;
    NameOA: TcxLabel;
    TextOA: TcxLabel;
    RowOB: TPanel;
    ActOB: TcxLabel;
    HitOB: TcxLabel;
    TextOB: TcxLabel;
    RowSpan: TPanel;
    Heading: TLabel;
    Tight: TPanel;
    RowTA: TPanel;
    ActTA: TcxLabel;
    NameTA: TcxLabel;
    TextTA: TcxLabel;
    RowTB: TPanel;
    ActTB: TcxLabel;
    HitTB: TcxLabel;
    TextTB: TcxLabel;
    Wrapped: TPanel;
    WRow0: TPanel;
    WCell0: TcxLabel;
    WText0: TcxLabel;
    WRow1: TPanel;
    HitNarrow: TcxLabel;
    WText1: TcxLabel;
    WRow2: TPanel;
    WCell2: TcxLabel;
    WText2: TcxLabel;
  end;

var
  TableForm: TTableForm;

implementation

{$R *.dfm}

end.
