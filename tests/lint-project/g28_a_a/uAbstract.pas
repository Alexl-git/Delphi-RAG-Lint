unit uAbstract;

interface

type
  TShape = class
    procedure Draw; virtual; abstract;
  end;
implementation
type
  THolder = class
  type
    TShape = record X: Integer; end;
  end;
procedure Make;
var S: TObject;
begin
  S := TShape.Create; // HIT abstract-method-instantiation
  S.Free;
end;

end.
