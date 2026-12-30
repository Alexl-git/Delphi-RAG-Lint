unit uMain;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TMainForm = class(TForm)
    Before: TEdit;
    Box: TPanel;
    Title: TLabel;
    Small: TLabel;
    Dot: TShape;
    Code: TEdit;
    Save: TButton;
    Lines: TMemo;
    Inner: TGroupBox;
    Flag: TCheckBox;
    After: TButton;
    Ticker: TTimer;
    procedure SaveClick(Sender: TObject);
  private
    procedure Fill;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

procedure TMainForm.SaveClick(Sender: TObject);
begin
  { the Box is only a frame }
  Code.Text:= '';
  Lines.Clear;
  if Sender = Save then
    Code.SetFocus;
  ActiveControl:= Code;
end;

procedure TMainForm.Fill;
begin
  with Ticker do
    Enabled:= True;
  Before.Left:= 8;
end;

end.
