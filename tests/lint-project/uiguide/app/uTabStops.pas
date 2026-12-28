unit uTabStops;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TTabStops = class(TForm)
    HitMouse: TButton;
    OkLetter: TButton;
    OkEnter: TButton;
    OkRead: TEdit;
    OkCode: TButton;
    procedure FormCreate(Sender: TObject);
  end;

var
  TabStops: TTabStops;

implementation

{$R *.dfm}

procedure TTabStops.FormCreate(Sender: TObject);
begin
  OkCode.TabStop:= True;
end;

end.
