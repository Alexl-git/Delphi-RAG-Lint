unit uMenus;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TMenus = class(TForm)
    Actions: TActionList;
    HitAltGr: TAction;
    OkShift: TAction;
    Menu: TMainMenu;
    HitMore: TMenuItem;
    OkOpen: TMenuItem;
  end;

var
  Menus: TMenus;

implementation

{$R *.dfm}

end.
