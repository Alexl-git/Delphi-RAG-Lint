unit PlainForm;

{ EVENTIDX24 fixture: a form class WITHOUT a forward declaration (the positive control:
  Btn2.OnClick = Btn2Click has its row on the base) holding a TPinger, whose class has a
  forward declaration in Pinger.pas: Pinger1.OnPing = Pinger1Ping. }

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Pinger;

type
  TPlainForm = class(TForm)
    Btn2: TButton;
    Pinger1: TPinger;
    procedure Btn2Click(Sender: TObject);
    procedure Pinger1Ping(pSender: TPinger);
  end;

var
  PlainFormInstance: TPlainForm;

implementation

{$R *.dfm}

procedure TPlainForm.Btn2Click(Sender: TObject);
begin
  Pinger1.Ping;
end;

procedure TPlainForm.Pinger1Ping(pSender: TPinger);
begin
  Caption := 'pinged';
end;

end.
