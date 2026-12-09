unit hlMain;

{ check-init fixture of run_v168_HBLOGIN.ps1: the auto-created main form whose button handler reads
  GCfg. }

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TMainForm = class(TForm)
    btnGo: TButton;
    procedure btnGoClick(Sender: TObject);
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

uses
  hlData;

procedure TMainForm.btnGoClick(Sender: TObject);
begin
  Tag:= GCfg;  // USE-GO
end;

end.