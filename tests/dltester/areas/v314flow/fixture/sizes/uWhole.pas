unit uWhole;

interface

uses
  Classes, Forms, StdCtrls, uSizeConsts;

type
  TWholeForm = class(TForm)
    OkWhole: TLabel;
    procedure FormCreate(Sender: TObject);
  end;

var
  WholeForm: TWholeForm;

implementation

{$R *.dfm}

procedure TWholeForm.FormCreate(Sender: TObject);
begin
  Font.Size := BASE_SIZE + 3;
end;

end.
