unit uBaseForm;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TBaseForm = class(TForm)
    BaseUpper: TButton;
    HitInBase: TEdit;
    HeirUpper: TButton;
    HitInHeir: TEdit;
  end;

implementation

{$R *.dfm}

end.
