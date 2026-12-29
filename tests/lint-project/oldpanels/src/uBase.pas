unit uBase;

interface

uses
  System.Classes, Vcl.ExtCtrls, Vcl.Forms;

type
  TBaseForm = class(TForm)
    TopPanel: TPanel;
    LeftPanel: TPanel;
    RightPanel: TPanel;
    PlainPanel: TPanel;
    OtherPanel: TPanel;
  end;

implementation

{$R *.dfm}

end.
