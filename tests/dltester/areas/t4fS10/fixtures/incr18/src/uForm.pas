unit uForm;

interface

uses
  Classes, Forms, StdCtrls, uUtil;

type
  TForm1 = class(TForm)
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
  private
    FCount: Integer;
  public
    function Count: Integer;
  end;

var
  Form1: TForm1;

implementation

{$R *.dfm}

procedure TForm1.Button1Click(Sender: TObject);
begin
  FCount := Helper(FCount);
end;

function TForm1.Count: Integer;
begin
  Result := FCount;
end;

end.