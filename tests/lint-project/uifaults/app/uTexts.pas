unit uTexts;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Grids;

type
  TForm7 = class(TForm)
    Button1: TButton;
    Label1: TLabel;
    Edit1: TEdit; // hit unconnected-control
    Memo1: TMemo; // hit unconnected-control
    Panel1: TPanel;
    CheckBox1: TCheckBox; // hit unconnected-control
    Label2: TLabel;
    Button3: TButton;
    Panel2: TPanel;
    Inside: TButton;
    Title1: TLabel;
    Label9: TLabel;
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TForm7.FormShow(Sender: TObject);
begin
  Label2.Caption := 'Ready';
end;

end.
