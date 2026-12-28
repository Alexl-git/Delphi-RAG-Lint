unit uStyleData;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TStyleData = class(TDataModule)
    HitStyle: TcxStyle;
    HitStyleText: TcxStyle;
    OkStyle: TcxStyle;
    OkBackground: TcxStyle;
    Sheet: TcxGridTableViewStyleSheet;
    OkStyleRed: TcxStyle;
    OkIndicator: TcxStyle;
    OkHidden: TcxStyle;
    LowStyle: TcxStyle;
  end;

implementation

{$R *.dfm}

end.
