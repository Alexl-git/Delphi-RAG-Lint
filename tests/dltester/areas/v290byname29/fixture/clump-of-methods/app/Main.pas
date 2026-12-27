// data-clump: 1
unit Main;

{ IAddress of Types has no such methods; IAddress of the stranger dictates them }

interface

uses
  Types;

type
  TAddress = class(TInterfacedObject, IAddress)
  public
    procedure Clear;
    procedure PrintLabel(const AStreet, ATown, AZip: string);
    function IsComplete(const AStreet, ATown, AZip: string): Boolean;
    function OneLine(const AStreet, ATown, AZip: string): string;
  end;

implementation

procedure TAddress.Clear;
begin
  Writeln('clear');
end;

procedure TAddress.PrintLabel(const AStreet, ATown, AZip: string);
begin
  Writeln(AStreet, AZip, ATown);
end;

function TAddress.IsComplete(const AStreet, ATown, AZip: string): Boolean;
begin
  Result:= (AStreet <> '') and (ATown <> '') and (AZip <> '');
end;

function TAddress.OneLine(const AStreet, ATown, AZip: string): string;
begin
  Result:= AStreet + ', ' + AZip + ' ' + ATown;
end;

end.
