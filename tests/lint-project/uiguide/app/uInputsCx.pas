unit uInputsCx;

{ DevExpress controls that take their size from their text: the form file stores no Height, and for a label no Width. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, cxControls;

type
  TInputsCx = class(TForm)
    PathLabel: TcxLabel;
    OkUnder: TcxTextEdit;
    CountLabel: TcxLabel;
    OkBeside: TcxTextEdit;
    HitBare: TcxTextEdit;
    FarLabel: TcxLabel;
    HitFar: TcxTextEdit;
    HighLabel: TcxLabel;
    EmptyLabel: TcxLabel;
    HitEmpty: TcxTextEdit;
    Box: TGroupBox;
    FixedLabel: TcxLabel;
    OkNotJudged: TcxTextEdit;
  end;

var
  InputsCx: TInputsCx;

implementation

{$R *.dfm}

end.