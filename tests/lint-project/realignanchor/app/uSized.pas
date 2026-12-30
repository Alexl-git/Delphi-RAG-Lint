unit uSized;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, cxLabel;

type
  TSizedForm = class(TForm)
    SideLarge: TPanel;
    InSideLarge: TPanel;
    HitLarge: TcxLabel;
    EdSideLarge: TEdit;
    SideSmall: TPanel;
    InSideSmall: TPanel;
    HitSmall: TcxLabel;
    EdSideSmall: TEdit;
    SideCount: TPanel;
    InSideCount: TPanel;
    HitCount: TcxLabel;
    EdSideCount: TEdit;
    procedure FormCreate(Sender: TObject);
    procedure Grow(pWidth: Integer);
  end;

var
  SizedForm: TSizedForm;

implementation

{$R *.dfm}

procedure TSizedForm.FormCreate(Sender: TObject);
begin
  if SideLarge.Width < 300 then SideLarge.Width:= 300;
  SideSmall.Width:= 200;
end;

procedure TSizedForm.Grow(pWidth: Integer);
begin
  SideCount.Width:= pWidth;
end;

end.
