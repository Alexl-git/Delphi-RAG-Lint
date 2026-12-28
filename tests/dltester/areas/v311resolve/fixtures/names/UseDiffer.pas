unit UseDiffer;

interface

type
  TDiffer = class
  end;

  TDiffer<T> = class
  end;

  TDifferClass = class of TObject;

function Differs(AClass: TDifferClass): Boolean;

implementation

function Differs(AClass: TDifferClass): Boolean;
begin
  Result:= TDiffer <> AClass;
end;

end.
