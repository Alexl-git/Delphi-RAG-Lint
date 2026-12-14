unit FR.Main;

{ FORMS-REACH-1 fixture: four launch shapes from one main form.
  btnDirect -> TfrmDirect.Create (direct Create, PROVED)
  btnReport -> NewReport factory, then ShowModal (PROVED through the factory)
  btnAuto   -> frmAuto.ShowModal, frmAuto made by Application.CreateForm in the .dpr (PROVED)
  btnMeta   -> OpenChild(TfrmMeta): metaclass hand-over (UNPROVED in slice 1, FORMS-REACH-2) }

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls;

type
  TFormClass = class of TForm;

  TfrmMain = class(TForm)
    btnDirect: TButton;
    btnReport: TButton;
    btnAuto: TButton;
    btnMeta: TButton;
    procedure btnDirectClick(Sender: TObject);
    procedure btnReportClick(Sender: TObject);
    procedure btnAutoClick(Sender: TObject);
    procedure btnMetaClick(Sender: TObject);
  private
    procedure OpenChild(AClass: TFormClass);
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

uses
  FR.Auto, FR.Direct, FR.Meta, FR.Factory;

procedure TfrmMain.OpenChild(AClass: TFormClass);
begin
  AClass.Create(Self).ShowModal;
end;

procedure TfrmMain.btnDirectClick(Sender: TObject);
begin
  TfrmDirect.Create(Self).ShowModal;
end;

procedure TfrmMain.btnReportClick(Sender: TObject);
begin
  NewReport(Self).ShowModal;
end;

procedure TfrmMain.btnAutoClick(Sender: TObject);
begin
  frmAuto.ShowModal;
end;

procedure TfrmMain.btnMetaClick(Sender: TObject);
begin
  OpenChild(TfrmMeta);
end;

end.