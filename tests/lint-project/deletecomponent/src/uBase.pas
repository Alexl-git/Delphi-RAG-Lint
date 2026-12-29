unit uBase;

interface

uses
  System.Classes, Vcl.Forms, uParts;

type
  TBaseForm = class(TForm)
    Holder: TPart;
    Linked: TPart;
    Loner: TLoner;
    Box: TPart;
    Inner: TPart;
    Overridden: TPart;
    FarLinked: TPart;
    Coded: TPart;
    First, Second: TPart;
    procedure FormCreate(Sender: TObject);
  private
    NoObject: TPart;
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}

procedure TBaseForm.FormCreate(Sender: TObject);
begin
  Coded.Tag:= 1;
end;

end.
