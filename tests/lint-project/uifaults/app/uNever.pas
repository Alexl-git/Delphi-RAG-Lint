unit uNever;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Grids;

type
  TNeverForm = class(TForm)
    HitOff: TButton;
    HitHidden: TPanel;
    Inner: TButton;
    HitList: TListBox;
    OkNamed: TButton;
    OkGrey: TLabel;
    OkNoHandler: TButton; // hit command-does-nothing
    MainMenu: TMainMenu;
    HitItem: TMenuItem;
    OkShortcut: TMenuItem;
    OkHeading: TMenuItem;
    OkOldLabel: TLabel;
    OkReadMe: TMemo;
    procedure OffClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TNeverForm.OffClick(Sender: TObject);
begin
end;

procedure TNeverForm.FormShow(Sender: TObject);
begin
  OkNamed.Enabled := True;
end;

end.
