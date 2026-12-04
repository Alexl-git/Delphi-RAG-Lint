unit ParenUnit;

{ v165 REVFIX-EXT item 4: a declaration written with an empty parameter list
  (Create(); overload;) is still the parameterless overload. }

interface

type
  TParen = class(TObject)
    constructor Create(); overload;
    constructor Create(const pB: string); overload;
  end;

implementation

constructor TParen.Create;
begin
  inherited Create;
end;

constructor TParen.Create(const pB: string);
begin
  inherited Create;
end;

end.