// datamodule-form-global: 0
unit Main;

{ TShared is a plain class in Types and a form in the stranger }

interface

uses
  System.Classes, Types;

type
  TOrderModule = class(TDataModule)
  public
    function Condition: string;
  end;

implementation

function TOrderModule.Condition: string;
begin
  Result:= 'NAME LIKE ' + Shared.Filter;
end;

end.
