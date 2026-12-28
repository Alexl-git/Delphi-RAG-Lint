unit uOld;

interface

uses
  System.Math, System.Classes, Vcl.StdCtrls, Vcl.Forms;

type
  TOld = class(TForm)
    Button1: TButton;
    procedure FormCreate(Sender: TObject);
  private
    Amount: Integer;
  public
    function Larger(pLeft, pRight: Integer): Integer;
    function Choose(pFlag: Boolean): Integer;
    Procedure Work(pLeft, pRight: Integer);
  end;

implementation

{$R *.dfm}

procedure TOld.FormCreate(Sender: TObject);
begin
  Button1.Caption := 'x';
end;

function TOld.Larger(pLeft, pRight: Integer): Integer;
begin
  if pLeft > pRight then
    Result := pLeft
  else
    Result := pRight;
end;

function TOld.Choose(pFlag: Boolean): Integer;
begin
  if pFlag then
    Result := 12
  else
    Result := 7;
end;

Procedure TOld.Work(pLeft, pRight: Integer);
begin
  // Amount := pLeft + 5;
  if pLeft > 0 then
    if pRight > 0 then
      Amount := pLeft;
  if pLeft > 5 then
  begin
    Amount := PLEFT;
  end;   
end;

end.
