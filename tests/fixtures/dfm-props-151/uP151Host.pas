unit uP151Host;
interface
uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.ActnList, uP151LateHooks;
type
  TfrmP151Host = class(TForm)
    btnLate: TButton;
    btnLate2: TButton;
    alHost: TActionList;
    actLate2: TAction;
    procedure btnLateClick(Sender: TObject);
    procedure btnLate2Click(Sender: TObject);
  private
    FGo: procedure of object;
    procedure DoLate;
    procedure DoLateTwo;
  end;
var
  frmP151Host: TfrmP151Host;
implementation
{$R *.dfm}
procedure TfrmP151Host.btnLateClick(Sender: TObject);
begin
  FGo:= DoLate;
  FGo;
end;
procedure TfrmP151Host.btnLate2Click(Sender: TObject);
begin
  FGo:= DoLateTwo;
  FGo;
end;
procedure TfrmP151Host.DoLate;
begin
  LateHook();
end;
procedure TfrmP151Host.DoLateTwo;
begin
  Late2Hook();
end;
end.
