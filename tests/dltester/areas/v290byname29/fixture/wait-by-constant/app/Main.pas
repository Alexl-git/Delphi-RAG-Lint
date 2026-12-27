// ui-handler-reaches-blocking-wait: 0
unit Main;

{ Pause is short in Types and long in the stranger }

interface

uses
  System.SysUtils, Vcl.Forms, Vcl.StdCtrls, Types;

type
  TMainForm = class(TForm)
    RetryButton: TButton;
    procedure RetryButtonClick(Sender: TObject);
    procedure SendLater;
  end;

implementation

{$R *.dfm}

procedure TMainForm.SendLater;
begin
  Sleep(Pause);
end;

procedure TMainForm.RetryButtonClick(Sender: TObject);
begin
  SendLater;
end;

end.
