// ui-handler-reaches-blocking-wait: 0
unit Main;

{ IsSlow is False in Types and True in the stranger }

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
  if IsSlow then Sleep(5000);
end;

procedure TMainForm.RetryButtonClick(Sender: TObject);
begin
  SendLater;
end;

end.
