unit uFwdForm;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TFwdForm = class;

  TFwdHelper = class
  public
    FOwner: TFwdForm;
  end;

  TFwdForm = class(TForm)
    Button1: TButton;
    Panel1: TPanel;
    Inner1: TButton;
  end;

var
  FwdForm: TFwdForm;

implementation

{$R *.dfm}

end.
