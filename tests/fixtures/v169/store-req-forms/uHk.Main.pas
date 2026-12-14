unit uHk.Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, uHk.Plan;

type
  TfrmHkMain = class(TForm)
    btnEdit: TButton;
    btnView: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnEditClick(Sender: TObject);
    procedure btnViewClick(Sender: TObject);
  private
    FPlan: THkPlan;
  end;

var
  frmHkMain: TfrmHkMain;

implementation

{$R *.dfm}

procedure TfrmHkMain.FormCreate(Sender: TObject);
begin
  FPlan:= THkPlan.Create;
end;

procedure TfrmHkMain.btnEditClick(Sender: TObject);
begin
  FPlan.EditForm;
end;

procedure TfrmHkMain.btnViewClick(Sender: TObject);
begin
  FPlan.ViewForm;
end;

end.