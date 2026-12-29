unit uUser;

interface

uses
  OldShelf;

procedure Run(AShelf: TShelf; AOther: OldShelf.TShelf);

implementation

procedure Run(AShelf: TShelf; AOther: OldShelf.TShelf);
begin
  AShelf.Put(1);
  AOther.Put(2);
  MakeShelf;
  OldShelf.MakeShelf;
  TShelf(AOther).Put(3);
end;

end.
