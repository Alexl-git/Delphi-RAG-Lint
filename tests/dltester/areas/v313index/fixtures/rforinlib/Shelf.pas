unit Shelf;

interface

type
  TPage = class
  public
    Text: string;
  end;

  TPageWalker = class
  private
    function GetCurrent: TPage;
  public
    function MoveNext: Boolean;
    property Current: TPage read GetCurrent;
  end;

  TPages = class
  public
    function GetEnumerator: TPageWalker;
  end;

  TTitles = array of string;

  TBook = class
  private
    FPages: TPages;
    FTitles: TTitles;
  public
    property Pages: TPages read FPages;
    property Titles: TTitles read FTitles;
  end;

implementation

function TPageWalker.GetCurrent: TPage;
begin
  Result := nil;
end;

function TPageWalker.MoveNext: Boolean;
begin
  Result := False;
end;

function TPages.GetEnumerator: TPageWalker;
begin
  Result := nil;
end;

end.