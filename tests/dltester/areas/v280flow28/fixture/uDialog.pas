unit uDialog;

interface

uses
  Windows, Messages, Classes, Controls, Forms, StdCtrls;

type
  TfrmDialog = class(TForm)
    btnOk: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormHide(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnOkClick(Sender: TObject);
  public
    destructor Destroy; override;
    procedure CloseSelf;
    procedure EndModal;
    procedure EndNothing;
    procedure CloseMemo(AMemo: TMemo);
  end;

var
  frmDialog: TfrmDialog;

implementation

uses
  uLog;

{$R *.DFM}

destructor TfrmDialog.Destroy;
begin
  LogLine('gone');
  inherited Destroy;
end;

procedure TfrmDialog.FormCreate(Sender: TObject);
begin
  LogLine('create');
end;

procedure TfrmDialog.FormShow(Sender: TObject);
begin
  LogLine('show');
end;

procedure TfrmDialog.FormActivate(Sender: TObject);
begin
  LogLine('activate');
end;

procedure TfrmDialog.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  LogLine('query');
end;

procedure TfrmDialog.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  LogLine('close');
end;

procedure TfrmDialog.FormHide(Sender: TObject);
begin
  LogLine('hide');
end;

procedure TfrmDialog.FormDestroy(Sender: TObject);
begin
  LogLine('destroy');
end;

procedure TfrmDialog.btnOkClick(Sender: TObject);
begin
  LogLine('ok');
end;

procedure TfrmDialog.CloseSelf;
begin
  Close;
end;

procedure TfrmDialog.EndModal;
begin
  ModalResult:= mrOk;
end;

procedure TfrmDialog.EndNothing;
begin
  ModalResult:= mrNone;
end;

procedure TfrmDialog.CloseMemo(AMemo: TMemo);
begin
  with AMemo do Show;
end;

end.
