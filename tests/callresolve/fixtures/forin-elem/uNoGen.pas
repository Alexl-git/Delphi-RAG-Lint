unit uNoGen;

interface

uses uDefs, uLibOther;

procedure NoUses(const L: TList<TFoo>);

implementation

procedure NoUses(const L: TList<TFoo>);
begin
  for var X in L do
    X.Bar; // NL5
end;

end.
