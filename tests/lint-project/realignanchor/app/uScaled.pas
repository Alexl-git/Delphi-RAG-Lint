unit uScaled;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, cxLabel;

type
  TScaledForm = class(TForm)
    SideLargeS: TPanel;
    InSideLargeS: TPanel;
    HitLargeS: TcxLabel;
    EdSideLargeS: TEdit;
    SideSmallS: TPanel;
    InSideSmallS: TPanel;
    HitSmallS: TcxLabel;
    EdSideSmallS: TEdit;
    SideCountS: TPanel;
    InSideCountS: TPanel;
    HitCountS: TcxLabel;
    EdSideCountS: TEdit;
    procedure FormCreate(Sender: TObject);
    procedure Grow(pWidth: Integer);
  end;

var
  ScaledForm: TScaledForm;

implementation

{$R *.dfm}

procedure TScaledForm.FormCreate(Sender: TObject);
begin
  if SideLargeS.Width < 300 then SideLargeS.Width:= 300;
  SideSmallS.Width:= 200;
end;

procedure TScaledForm.Grow(pWidth: Integer);
begin
  SideCountS.Width:= pWidth;
end;

end.
