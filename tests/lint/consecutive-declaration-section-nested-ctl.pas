unit ConsecutiveSectionNestedCtl;

{ 1.70 SMALLROWS positive control: two plain sections of the same visibility ARE consecutive, also
  when the first one starts with a nested type section (it ends in fields, so the keyword is redundant). }

interface

type
  TPlain = class
  private
    FA: Integer;
  private
    FB: Integer;
  end;

  TTypeThenFields = class
  strict private type
    TEntry = record
      Id: Int64;
    end;
  strict private var
    FEntries: TArray<TEntry>;
  strict private
    FCount: Integer;
  end;

implementation

end.