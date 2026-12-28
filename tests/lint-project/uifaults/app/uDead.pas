unit uDead;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Menus;

type
  TDeadForm = class(TForm)
    OkAdd: TButton;
    OkClose: TButton;
    OkMoved: TButton;
    HitButton: TButton; // hit command-does-nothing
    OkHelpText: TMemo;
    OkNote: TEdit;
    Memo1: TMemo; // hit unconnected-control
    OkMenu: TMainMenu;
    OkFile: TMenuItem;
    OkOpen: TMenuItem;
    OkLine: TMenuItem;
    OkBySize: TMenuItem;
    HitByName: TMenuItem; // hit command-does-nothing
    HitPrint: TMenuItem; // hit command-does-nothing
    procedure OkAddClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TDeadForm.OkAddClick(Sender: TObject);
begin
  OkMoved.OnClick := OkAddClick;
end;

end.
