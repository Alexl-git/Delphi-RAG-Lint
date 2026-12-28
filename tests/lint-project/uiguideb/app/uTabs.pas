unit uTabs;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.ActnList;

type
  TTabs = class(TForm)
    HitPages: TPageControl;
    Sheet1: TTabSheet;
    OkTwo: TPageControl;
    Sheet2: TTabSheet;
    Sheet3: TTabSheet;
    OkGrows: TPageControl;
    Sheet4: TTabSheet;
    procedure AddPage;
  end;

var
  Tabs: TTabs;

implementation

{$R *.dfm}

procedure TTabs.AddPage;
begin
  TTabSheet.Create(Self).Parent:= OkGrows;
end;

end.
