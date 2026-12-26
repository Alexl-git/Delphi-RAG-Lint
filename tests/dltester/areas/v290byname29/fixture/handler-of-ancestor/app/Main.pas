// inherited-form-handler-without-inherited: 1
unit Main;

{ TBaseForm of Types has a FormCreate of its own; the stranger has a TBaseForm without one. }

interface

uses
  Types;

type
  TOrderForm = class(TBaseForm)
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormCreate(Sender: TObject);
begin
  Caption:= 'Order';
end;

end.
