unit FwdForm;

{ EVENTIDX24 fixture: a form class with a FORWARD declaration before its body. The .dfm
  binds OnCreate = FormCreate and Btn1.OnClick = Btn1Click; FormCreate binds a handler in
  code (CODEBIND); UnusedHandler is bound nowhere (the control). }

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls;

type
  TFwdForm = class;

  TFwdForm = class(TForm)
    Btn1: TButton;
    Tmr: TTimer;
    procedure Btn1Click(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    procedure TmrTick(Sender: TObject);
    procedure UnusedHandler(Sender: TObject);
  end;

var
  FwdFormInstance: TFwdForm;

implementation

{$R *.dfm}

procedure TFwdForm.Btn1Click(Sender: TObject);
begin
  Caption := 'clicked';
end;

procedure TFwdForm.FormCreate(Sender: TObject);
begin
  Tmr.OnTimer := TmrTick; { CODEBIND }
end;

procedure TFwdForm.TmrTick(Sender: TObject);
begin
  Tag := Tag + 1;
end;

procedure TFwdForm.UnusedHandler(Sender: TObject);
begin
  Tag := 0;
end;

end.
