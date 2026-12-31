unit uCode;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics;

type
  TCodeForm = class(TForm)
    Bar: TPanel;
    Due: TPanel;
    HitDue: TPanel;
    Inner: TPanel;
    HitText: TEdit;
    NotMystery: TEdit;
    Sized: TPanel;
    NotSized: TEdit;
    Moved: TPanel;
    NotMoved: TEdit;
    Hidden: TPanel;
    NotHidden: TEdit;
    Kind: TPanel;
    HitKind: TEdit;
    Panes: TRzSplitter;
    Lower: TPanel;
    HitPane: TEdit;
    NotPane: TEdit;
    Fits: TPanel;
    OkFits: TEdit;
    Roll: TScrollBox;
    OkRoll: TEdit;
    procedure Fill(pDue: Boolean);
  end;

implementation

{$R *.dfm}

procedure TCodeForm.Fill(pDue: Boolean);
begin
  Due.Visible:= pDue;
  Due.Caption:= 'Past due';
  Due.Color:= clYellow;
  HitText.Text:= 'Formula';
  Sized.Width:= 200;
  NotMoved.Left:= 0;
end;

end.