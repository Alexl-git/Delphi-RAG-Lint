unit uHolder;

interface

uses
  System.Classes, Vcl.Forms, uQuiet;

type
  THolderForm = class(TForm)
    NamedQuiet: TQuiet;
    IdleQuiet: TQuiet;
    procedure FormCreate(Sender: TObject);
  end;

var
  HolderForm: THolderForm;

implementation

{$R *.dfm}

const
  Names: array[0..1] of string = ('namedquiet', '');

procedure THolderForm.FormCreate(Sender: TObject);
begin
  { 'IdleQuiet' in a comment is no use }
  for var I:= 0 to 1 do
    if Names[I] <> '' then
      FindComponent(Names[I]).Tag:= 1;
  Caption:= 'NamedQuiet';
end;

end.
