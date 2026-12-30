unit uAnchor;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, cxLabel;

type
  TAnchorForm = class(TForm)
    P1: TPanel;
    HitRight: TcxLabel;
    P2: TPanel;
    HitCentre: TcxLabel;
    P3: TPanel;
    HitPush: TLabel;
    LiveRight: TcxLabel;
    LiveCentre: TcxLabel;
    StoredMid: TcxLabel;
    EdPush: TEdit;
    P4: TPanel;
    HitDock: TcxLabel;
    EdDock: TEdit;
    P5: TPanel;
    HitDown: TcxLabel;
    P6: TPanel;
    HitOld: TcxLabel;
    EdOld: TEdit;
    P7: TPanel;
    HitWrap: TLabel;
    WrapAuto: TcxLabel;
    P8: TPanel;
    HitRepo: TLabel;
    Repo: TcxLabel;
    P9: TPanel;
    HitFull: TcxLabel;
    EdFull: TEdit;
  end;

var
  AnchorForm: TAnchorForm;

implementation

{$R *.dfm}

end.
