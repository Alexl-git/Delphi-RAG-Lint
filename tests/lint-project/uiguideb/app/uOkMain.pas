unit uOkMain;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.ActnList;

type
  TOkMain = class(TForm)
    procedure AskName;
    procedure AskAgain;
  end;

var
  OkMain: TOkMain;

implementation

uses
  uHitWith;

{$R *.dfm}

procedure TOkMain.AskName;
begin
  THitWith.Create(Self).ShowModal;
end;

procedure TOkMain.AskAgain;
begin
  OkMain.Hint:= 'asked';
  with THitWith.Create(Self) do
    ShowModal;
end;

end.
