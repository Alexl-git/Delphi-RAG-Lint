// container-items-leak: 1
unit Main;

{ TPage is a class of Types; the stranger has a record of that name. }

interface

uses
  System.Generics.Collections,
  Types;

procedure ShowPages;

implementation

procedure ShowPages;
var
  Pages: TList<TPage>;
begin
  Pages:= TList<TPage>.Create;
  try
    Pages.Add(TPage.Create);
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;

end.
