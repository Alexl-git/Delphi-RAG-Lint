unit uFolders;

interface

uses
  Windows, Messages, Classes, Controls, Forms, ExtCtrls;

type
  TfrmFolders = class(TForm)
    Timer1: TTimer;
    procedure Timer1Timer(Sender: TObject);
  private
    procedure WMUser6(var Msg: TMessage); message WM_USER + 6;
  end;

var
  frmFolders: TfrmFolders;

implementation

uses
  uMain, uWork;

{$R *.DFM}

procedure TfrmFolders.Timer1Timer(Sender: TObject);
begin
  Timer1.Enabled:= False;
  PostMessage(Handle, WM_USER+6, 0, 0);
end;

procedure TfrmFolders.WMUser6(var Msg: TMessage);
begin
  RunDueItems;
  RunDataDisplay;
  if frmMain <> nil then
    PostMessage(frmMain.Handle, wm_User+6, 0, 0);
end;

end.
