unit uTwice;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Grids;

type
  TTwiceForm = class(TForm)
    MainMenu: TMainMenu;
    OkSave: TMenuItem;
    HitSave: TMenuItem;
    OkSameHandler: TMenuItem;
    OkFirst: TButton;
    HitSecond: TButton;
    OkBelow: TButton;
    OkDots: TButton;
    OkDotsToo: TButton;
    OkFar: TButton;
    procedure FarClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure OtherClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TTwiceForm.FarClick(Sender: TObject);
begin
end;

procedure TTwiceForm.SaveClick(Sender: TObject);
begin
end;

procedure TTwiceForm.OtherClick(Sender: TObject);
begin
end;

end.
