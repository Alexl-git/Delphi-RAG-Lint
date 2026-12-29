unit uPlain;

interface

uses
  Classes, Forms, StdCtrls, uSizeConsts;

type
  TPlainForm = class(TForm)
    HitPlain: TLabel;
    procedure FormCreate(Sender: TObject);
  end;

var
  PlainForm: TPlainForm;

implementation

{$R *.dfm}

procedure TPlainForm.FormCreate(Sender: TObject);
begin
  Caption := 'Plain';
end;

end.
