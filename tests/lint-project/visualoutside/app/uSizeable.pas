unit uSizeable;

{ A form the user can enlarge. A control whose name starts with Hit is reported, one that starts with Ok is not. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBCGrids;

type
  TSizeable = class(TForm)
    TopPanel: TPanel;
    HitDown: TButton;
    OkRight: TButton;
    HitTiedRight: TButton;
    HitLeft: TEdit;
    OkInside: TButton;
    OkOnePixel: TButton;
    HitWhollyBelow: TEdit;
    OkBevel: TBevel;
    OkHidden: TButton;
    OkMoved: TButton;
    OkOtherUnit: TButton;
    ClientPanel: TPanel;
    OkGrows: TButton;
    OkGrowsDown: TButton;
    OkWhollyGrows: TButton;
    ScrollArea: TScrollBox;
    OkScrolls: TButton;
    SelfSized: TPanel;
    OkSelfSized: TButton;
    Resized: TPanel;
    OkParentResized: TButton;
    Fixed: TPanel;
    HitCorner: TButton;
    HitWhollyRight: TButton;
    Inner: TPanel;
    OkInInner: TButton;
    Tied: TPanel;
    OkOtherDesignSize: TButton;
    Box: TGroupBox;
    OkBlankEnd: TLabel;
    HitText: TLabel;
    OkUnknownText: TLabel;
    OkCheckEnd: TCheckBox;
    HitCheck: TCheckBox;
    OkOnForm: TButton;
    procedure Arrange;
  end;

var
  Sizeable: TSizeable;

implementation

{$R *.dfm}

procedure TSizeable.Arrange;
begin
  OkMoved.Top:= 8;
  Resized.Width:= 300;
  OkUnknownText.Caption:= Name; { nobody can tell here how long the text is }
end;

end.
