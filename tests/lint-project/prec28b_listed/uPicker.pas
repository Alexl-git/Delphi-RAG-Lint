unit uPicker;

{ PREC28-B: a form unit only the program lists; its initialization section registers the class. }

interface

uses
  System.Classes, Vcl.Forms;

type
  TPicker = class(TForm)
  end;

implementation

{$R *.dfm}

initialization
  RegisterClass(TPicker);
  TPageFactory.Create(TPicker, 'Picker');
end.
