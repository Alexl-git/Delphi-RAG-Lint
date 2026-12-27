unit Types;

interface

uses
  System.Classes;

type
  TPart = class(TComponent)
  end;
  TPartKind = class of TPart;

function GetKind: TPartKind;

implementation

function GetKind: TPartKind;
begin
  Result:= TPart;
end;

end.
