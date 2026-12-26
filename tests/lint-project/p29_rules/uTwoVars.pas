unit uTwoVars;

interface

uses
  System.Variants;

type
  TDocs = class
  public
    procedure Close(var ASave, AFormat: OleVariant);
  end;

procedure CloseAll(const ADocs: TDocs);

implementation

procedure TDocs.Close(var ASave, AFormat: OleVariant);
begin
  ASave:= AFormat;
end;

procedure CloseAll(const ADocs: TDocs);
begin
  { the argument that is left out; an automation server does not write into it }
  ADocs.Close(EmptyParam, EmptyParam);
  ADocs.Close(System.Variants.EmptyParam, System.Variants.EmptyParam);
  var Both: OleVariant:= 1;
  ADocs.Close(Both, Both); // HIT
end;

end.
