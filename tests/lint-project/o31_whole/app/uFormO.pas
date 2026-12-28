unit uFormO;

interface

uses
  Classes, Forms, StdCtrls;

type
  TFormO = class(TForm)
    edName: TEdit;
    edTown: TEdit;
    lbNote: TLabel;
  end;

var
  FormO: TFormO;

implementation

{$R *.dfm}

end.