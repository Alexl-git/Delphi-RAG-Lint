unit uCode;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBCtrls, Vcl.DBCGrids, cxLabel;

type
  TCodeForm = class(TForm)
    HitCode: TLabel;
    EdCode: TEdit;
    PanelMade: TPanel;
    HitMade: TLabel;
    PanelFree: TPanel;
    HitPanel: TLabel;
    procedure Arrange;
  private
    FMade: TEdit;
  end;

var
  CodeForm: TCodeForm;

implementation

{$R *.dfm}

procedure TCodeForm.Arrange;
begin
  with EdCode do
    Tag:= 1;
  EdCode.Left:= 80;
  FMade:= TEdit.Create(Self);
  FMade.Parent:= PanelMade;
  FMade.Left:= 80;
end;

end.
