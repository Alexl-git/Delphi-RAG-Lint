unit uTwo;

{ The form file is a template with two forms: nobody can read it, the other forms are checked all the same. }

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TTwoForms = class(TForm)
    OkTemplate: TLabel;
  end;

implementation

{$R *.dfm}

end.
