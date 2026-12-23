unit ClickForm;

{ EVENTFIX24 fixture: a plain (not forward-declared) form whose .dfm binds events of the
  forward-declared components of Clicker and of a library TButton. }

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Clicker;

type
  TClickForm = class(TForm)
    Clicker1: TFwdClicker;
    Caller1: TFwdCaller;
    Btn3: TButton;
    procedure Clicker1Click(pSender: TFwdClicker);
    procedure Caller1Fire(pSender: TFwdCaller);
    procedure Btn3Click(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TClickForm.Clicker1Click(pSender: TFwdClicker);
begin
  Tag:= 1;
end;

procedure TClickForm.Caller1Fire(pSender: TFwdCaller);
begin
  Tag:= 2;
end;

procedure TClickForm.Btn3Click(Sender: TObject);
begin
  Tag:= 3;
end;

end.
