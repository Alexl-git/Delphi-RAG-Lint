unit uPages;

{ The file stores no size for a tab sheet: 200 x 100 is calculated, an aligned child can prove more. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls;

type
  TPages = class(TForm)
    Frame: TPanel;
    OkCropped: TEdit;
    TiedAlike: TPanel;
    HitTiedAlike: TButton;
    Icons: TPanel;
    OkPicture: TIcon;
    HitOneEdge: TEdit;
    HitPicture: TIcon;
    OkLargerHere: TLabel;
    RolledUp: TPanel;
    OkRolledUp: TButton;
    Tabs: TPageControl;
    Plain: TTabSheet;
    OkInDoubt: TButton;
    HitPageLow: TButton;
    HitNotWholly: TButton;
    Filled: TTabSheet;
    Back: TPanel;
    OkFilled: TButton;
  end;

var
  Pages: TPages;

implementation

{$R *.dfm}

end.
