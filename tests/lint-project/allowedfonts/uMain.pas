unit uMain;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBGrids;

type
  TMainForm = class(TForm)
    FollowsForm: TLabel;
    OwnFont: TLabel;
    AllowedFont: TLabel;
    OnlyBold: TLabel;
    FontIsUndone: TLabel;
    Box: TPanel;
    FollowsBox: TLabel;
    Chooser: TFontDialog;
    Grid: TDBGrid;
    procedure FormCreate(Sender: TObject);
  end;

var
  MainForm: TMainForm;

implementation

uses
  uNames;

{$R *.dfm}

procedure TMainForm.FormCreate(Sender: TObject);
begin
  OwnFont.Font.Name := 'Courier New';
  AllowedFont.Font.Name := FIXED_FONT;
  AllowedFont.Font.Name := TEXT_FONT;
  OnlyBold.Font.Name := Screen.IconFont.Name;
  Excel.ActiveSheet.Font.Name := 'Calibri';
end;

end.
