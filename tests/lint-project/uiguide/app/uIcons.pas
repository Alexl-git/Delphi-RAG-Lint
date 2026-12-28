unit uIcons;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TIcons = class(TForm)
    HitIcon: TSpeedButton;
    OkHint: TSpeedButton;
    OkText: TSpeedButton;
    OkCode: TSpeedButton;
    OkAction: TSpeedButton;
    Actions: TActionList;
    PrintAction: TAction;
    procedure FormCreate(Sender: TObject);
  end;

var
  Icons: TIcons;

implementation

{$R *.dfm}

procedure TIcons.FormCreate(Sender: TObject);
begin
  OkCode.Hint:= 'Find';
end;

end.
