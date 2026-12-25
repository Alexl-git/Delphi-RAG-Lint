unit uMain;

interface

uses
  Windows, Messages, Classes, Controls, Forms, StdCtrls;

type
  TfrmMain = class(TForm)
    btnStats: TButton;
    btnPlain: TButton;
    procedure btnStatsClick(Sender: TObject);
    procedure btnPlainClick(Sender: TObject);
  private
    procedure WMUser6(var Msg: TMessage); message wm_User+6;
    procedure WMUser8(var Msg: TMessage); message WM_USER+8;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  uStats, uFolders, uWork;

{$R *.DFM}

procedure TfrmMain.btnStatsClick(Sender: TObject);
var
  frm: TfrmStats;
begin
  frm:= TfrmStats.Create(Application);
  frm.ShowModal;
  frm.Free;
  if frmFolders <> nil then
  begin
    frmFolders.Timer1.Enabled:= True;
    frmFolders.Timer1.Interval:= 1000;
  end;
end;

procedure TfrmMain.btnPlainClick(Sender: TObject);
begin
  btnPlain.Enabled:= True;
  LogLine('plain');
end;

procedure TfrmMain.WMUser6(var Msg: TMessage);
begin
  RunDueItems;
end;

procedure TfrmMain.WMUser8(var Msg: TMessage);
begin
  LogLine('eight');
end;

end.
