unit uDialogEx;

interface

uses
  Classes, Forms, uDialog;

type
  TfrmDialogEx = class(TfrmDialog)
    procedure ExShow(Sender: TObject);
  end;

var
  frmDialogEx: TfrmDialogEx;

implementation

uses
  uLog;

{$R *.DFM}

procedure TfrmDialogEx.ExShow(Sender: TObject);
begin
  LogLine('ex');
end;

end.
