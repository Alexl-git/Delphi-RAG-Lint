unit SeesA;

interface

uses
  LibA, Maker;

type
  TOwner = class
  public
    function Docs: TArray<TDoc>;
    procedure Each;
  end;

procedure Run(pMaker: TMaker);

implementation

function TOwner.Docs: TArray<TDoc>;
begin
  Result := nil;
end;

procedure TOwner.Each;
begin
  for var E in Docs do
    E.Add;
end;

procedure Run(pMaker: TMaker);
begin
  var A := NewDoc;
  A.Add;
  var B := pMaker.Build;
  B.Add;
  var C := pMaker.Over(1);
  C.Add;
end;

end.
