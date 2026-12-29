unit Readers;

interface

uses
  Shelves;

type
  TReader = class
    Shelf: TShelf;
    class procedure Put(const AText: string); overload; static; // @text
    class procedure Put(AMark: Char); overload; static; // @mark
    procedure Go(AShelf: TShelf; I: Integer);
  end;
  TOwnShelf = class(TShelf)
    procedure Go(I: Integer);
  end;

procedure Run;

implementation

class procedure TReader.Put(const AText: string);
begin
  Writeln('text');
end;

class procedure TReader.Put(AMark: Char);
begin
  Writeln('mark');
end;

procedure TReader.Go(AShelf: TShelf; I: Integer);
begin
  Put(AShelf.Texts[I]); // shelf-property
  Put(Shelf.Texts[I + 1]); // shelf-of-field
  Put(AShelf[I]); // shelf-default
  Put(AShelf.Name[I]); // shelf-character
  Put(AShelf.Texts[I][1]); // shelf-property-character
  with AShelf do
  begin
    Put(Texts[I]); // shelf-with
    Put(Name[I]); // shelf-with-character
  end;
end;

procedure TOwnShelf.Go(I: Integer);
begin
  TReader.Put(Texts[I]); // shelf-inherited
  TReader.Put(Self[I]); // shelf-inherited-default
  TReader.Put(Name[I]); // shelf-inherited-character
  TReader.Put(Self.Texts[I]); // shelf-inherited-self
end;

procedure Run;
begin
  var Reader: TReader:= TReader.Create;
  Reader.Shelf:= TShelf.Create;
  Reader.Go(Reader.Shelf, 1);
  var Own: TOwnShelf:= TOwnShelf.Create;
  Own.Go(1);
end;

end.
