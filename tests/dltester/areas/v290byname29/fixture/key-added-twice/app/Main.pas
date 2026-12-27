// duplicate-dictionary-key: 1
unit Main;

{ First is a constant in Types and a function in the stranger }

interface

uses
  System.Generics.Collections, Types;

procedure Show;

implementation

procedure Show;
var
  Names: TDictionary<Integer, string>;
begin
  Names:= TDictionary<Integer, string>.Create;
  try
    Names.Add(First, 'a');
    Names.Add(First, 'b');
  finally
    Names.Free;
  end;
end;

end.
