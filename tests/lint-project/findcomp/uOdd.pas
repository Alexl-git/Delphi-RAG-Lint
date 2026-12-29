unit uOdd;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, UnitOfAnotherCompany;

type
  { nobody knows what the ancestor brings along }
  TOddForm = class(TAnotherCompanyForm)
    procedure OddClick(Sender: TObject);
  end;

  { its own FindComponent, and no form }
  TNameList = class
    function FindComponent(const pName: string): TObject;
    procedure Look;
  end;

implementation

{$R *.dfm}

procedure TOddForm.OddClick(Sender: TObject);
begin
  FindComponent('OkUnknownAncestor').Free;
end;

function TNameList.FindComponent(const pName: string): TObject;
begin
  Result:= nil;
end;

procedure TNameList.Look;
begin
  FindComponent('OkInAList').Free;
end;

end.
