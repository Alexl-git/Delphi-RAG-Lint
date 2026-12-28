unit uDlg; // HIT dfm-component-unused @uDlg.dfm:6
// OK dfm-component-unused @uCppForm.dfm:6

interface

uses
  Classes, Forms;

type
  TOpenDialog = class(TComponent)
  end;

  TDlg = class(TForm)
    LostHere: TOpenDialog;
  end;

implementation

{$R *.dfm}

end.