unit uCommands;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.ActnList;

type
  TCommands = class(TForm)
    Actions: TActionList;
    HitFilter: TAction;
    OkLeave: TAction;
    OkNext: TAction;
    HitCloseAll: TAction;
    OkPaint: TAction;
    OkPick: TAction;
    OkCopy: TAction;
    Menu: TMainMenu;
    FileMenu: TMenuItem;
    HitFont: TMenuItem;
    OkFont: TMenuItem;
    HitOpen: TMenuItem;
    OkOpen: TMenuItem;
    OkSave: TMenuItem;
    OkAbout: TMenuItem;
    ExitMenu: TMenuItem;
    OpenDialog: TOpenDialog;
    HitWordy: TButton;
    OkWordy: TButton;
    OkStatusBar: TButton;
    OkSwitchedOff: TButton;
    procedure OpenClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure AboutClick(Sender: TObject);
  private
    FName: string;
  end;

var
  Commands: TCommands;

implementation

{$R *.dfm}

procedure TCommands.OpenClick(Sender: TObject);
begin
  if OpenDialog.Execute then
    FName:= 'opened';
end;

procedure TCommands.SaveClick(Sender: TObject);
begin
  if FName = '' then
    OpenDialog.Execute;
end;

procedure TCommands.AboutClick(Sender: TObject);
begin
  FName:= '';
end;

end.
