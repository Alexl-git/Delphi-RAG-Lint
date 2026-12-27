unit uDialog;

{ A dialog keeps its size, so even an aligned panel does not grow. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBCGrids;

type
  TDialog = class(TForm)
    HitOnDialog: TButton;
    Client: TPanel;
    HitClientFixed: TButton;
  end;

var
  Dialog: TDialog;

implementation

{$R *.dfm}


end.
