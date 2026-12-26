unit DRagLint.Site.Search;

{ drag-lint 2.8 -- the search data of the API reference site: every page and listed member by name, one line of context for
  each, and the words of the doc texts. DRagLint.Site.SearchScript holds the script that reads it.

  The files are scripts, because a page opened from disk may not fetch data; each calls DL_SEARCH.part or DL_SEARCH.index.
    index.js     how many files of each kind there are, and what the first line of each stands for
    pages-N.js   one line per page: qualified name | kind | place | page number of its unit
    names-N.js   one line per different name, sorted: name | reference | reference ...
    texts-N.js   one line per entry: its doc text, or its declaration when it has none
    words-N.js   one line per word, sorted: word | the entries whose doc text holds it
  pages and names are read before the first search, a file of texts or words when a search needs it. An entry is a reference of
  a name; its number is its place in the names files.

  Determinism: everything is sorted by text or in page order; no time, no path of the run. }

interface

uses
  System.Generics.Collections, DRagLint.Site.Html, DRagLint.Site.Model, DRagLint.Site.Wiki;  // dl:ok uses-global-census@b4ea -- REVIEWED 2026-12-25 INT28: the folder names and the anchor prefix belong to the model of the site

const
  /// <summary>The folder of the search data, relative to the site root.</summary>
  SITE_SEARCH_DIR = 'search-data';

type
  /// <summary>One file of the search data.</summary>
  TSiteSearchFile = record
    /// <summary>The file name in SITE_SEARCH_DIR.</summary>
    Name: string;
    /// <summary>The whole text, 7-bit ASCII.</summary>
    Text: string;
  end;

  /// <summary>Collects the entries of a site and writes them as search data.</summary>
  /// <remarks>Names and texts are plain text and may hold any character. Not thread-safe.</remarks>
  TSiteSearchBuilder = class  // dl:ok high-response@18ac -- REVIEWED 2026-12-25: one builder writes four kinds of files that share the entry order; the word index and the text helpers are already apart
  strict private
    type
      TPageRow = record
        QName: string;
        Kind: Integer;
        Url: string;
        UnitPage: Integer;
      end;
      TEntry = record
        Name: string;
        Reference: string;
        Shown: string;
        Summary: string;
        Rest: string;
      end;
    var
      FPages: TList<TPageRow>;
      FEntries: TList<TEntry>;
      FKinds: TList<string>;
      FFiles: TList<TSiteSearchFile>;
    function KindNo(const pKind: string): Integer;
    procedure AddEntry(const pName, pReference, pDeclaration: string; const pDoc: TSiteDoc);
    function Sorted: TArray<Integer>;
    function AddParts(const pKind: string; const pRows: TArray<string>; pMaxChars: Integer): TArray<Integer>;
    function NameRows(const pOrder: TArray<Integer>): TArray<string>;
    function WordRows(const pOrder: TArray<Integer>; out pCommon: TArray<string>): TArray<string>;
  public
    /// <summary>Constructor: creates an empty builder.</summary>
    constructor Create;
    /// <summary>Destructor: frees the entries.</summary>
    destructor Destroy; override;
    /// <summary>Adds a page.</summary>
    /// <param name="pName">The name it is found under.</param>
    /// <param name="pQName">Its qualified name.</param>
    /// <param name="pKind">What it is: unit, class, area ...</param>
    /// <param name="pUrl">The file, relative to the site root.</param>
    /// <param name="pUnitPage">The number of the page of its unit; -1 when it is a unit itself or its unit has no page.</param>
    /// <param name="pDoc">Its doc comment.</param>
    /// <returns>The number of the page, counted from 0.</returns>
    function AddPage(const pName, pQName, pKind, pUrl: string; pUnitPage: Integer; const pDoc: TSiteDoc): Integer;
    /// <summary>Adds a declaration listed on a page.</summary>
    /// <param name="pPage">The number AddPage gave.</param>
    /// <param name="pPageQName">The qualified name of that page.</param>
    /// <param name="pMember">The declaration.</param>
    procedure AddMember(pPage: Integer; const pPageQName: string; const pMember: TSiteMember);
    /// <summary>The search data.</summary>
    /// <returns>The files in a fixed order; the same entries give the same files.</returns>
    function Files: TArray<TSiteSearchFile>;
  end;

/// <summary>A declaration as the pages show it.</summary>
/// <param name="pMember">The declaration.</param>
/// <returns>Plain text, for example <c>class function Load: Boolean</c>.</returns>
function MemberDeclaration(const pMember: TSiteMember): string;

/// <summary>The search data of a site.</summary>
/// <param name="pModel">The loaded model.</param>
/// <param name="pWikiPages">The pages a wiki adds; those with a SearchName are found too.</param>
/// <returns>The files for SITE_SEARCH_DIR.</returns>
function SiteSearchFiles(pModel: TSiteModel; const pWikiPages: TArray<TSiteWikiPage>): TArray<TSiteSearchFile>;

/// <summary>The list of all pages and members as plain JSON, for tools.</summary>
/// <param name="pModel">The loaded model.</param>
/// <param name="pWikiPages">The pages a wiki adds; those with a SearchName are listed first.</param>
/// <returns>An array of objects: n name, q qualified name, k kind, u link, s summary.</returns>
function SearchIndexJson(pModel: TSiteModel; const pWikiPages: TArray<TSiteWikiPage>): string;

/// <summary>Whether a file name is one that Files may give.</summary>
/// <param name="pName">The name without a folder.</param>
/// <returns>True for index.js and the numbered files.</returns>
function IsSearchFile(const pName: string): Boolean;

implementation

uses
  System.SysUtils, System.Hash, System.Math, System.RegularExpressions, System.Generics.Defaults;

const
  LF = #10;
  SEP = '|';
  SUMMARY_CHARS = 140;
  DECLARATION_CHARS = 160;
  JSON_HEX_DIGITS = 4;
  { a file of names or pages is always read whole, so few large ones; texts and words are read one by one }
  START_CHARS = 512 * 1024;
  TEXT_CHARS = 96 * 1024;
  WORD_CHARS = 64 * 1024;
  { a word of more than one text in COMMON_SHARE says nothing; in a small site every word is kept }
  COMMON_MIN = 500;
  COMMON_SHARE = 8;
  VERSION_CHARS = 12;
  MIN_WORD = 2;
  DIGITS = '0123456789abcdefghijklmnopqrstuvwxyz';
  LETTERS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
  { what drag-lint itself wrote into a comment: lists of names, no text }
  RE_GENERATED = '(?s)<!--\s*drag-lint:auto BEGIN.*?(?:drag-lint:auto END\s*-->|$)';
  GENERATED_ITEM = '<!-- drag-lint:auto';

type
  { one word and the entries that hold it }
  TWordRow = class
    Text: TStringBuilder;
    Last: Integer;
    Count: Integer;
    constructor Create;
    destructor Destroy; override;
  end;

  { the words of all texts; the entries must come in rising order }
  TWordIndex = class
  strict private
    FWords: TObjectDictionary<string, TWordRow>;
    procedure AddWord(const pWord: string; pEntry: Integer; pInSummary: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddText(const pText: string; pEntry: Integer; pInSummary: Boolean);
    { word|numbers, sorted; a word that more than pMost entries hold goes to pCommon }
    function Rows(pMost: Integer; out pCommon: TArray<string>): TArray<string>;
  end;

constructor TWordRow.Create;
begin
  inherited Create;
  Text:= TStringBuilder.Create;
  Last:= -1;
end;

destructor TWordRow.Destroy;
begin
  Text.Free;
  inherited Destroy;
end;

{ pText as a string literal that JSON and a script read alike }
function JsonString(const pText: string): string;
begin
  var SB:= TStringBuilder.Create(Length(pText) + 2);
  try
    SB.Append('"');
    for var C in pText do
      case C of
        '"': SB.Append('\"');
        '\': SB.Append('\\');
        #10: SB.Append('\n');
        #13: SB.Append('\r');
        #9: SB.Append('\t');
      else
        if (C < #32) or (C > #126) then
          SB.Append('\u').Append(IntToHex(Ord(C), JSON_HEX_DIGITS))
        else
          SB.Append(C);
      end;
    SB.Append('"');
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function JsonList(const pItems: TArray<string>): string;
begin
  var Quoted:= Copy(pItems);
  for var I:= 0 to High(Quoted) do
    Quoted[I]:= JsonString(Quoted[I]);
  Result:= '[' + string.Join(',', Quoted) + ']';
end;

function Base36(pValue: Integer): string;
begin
  Result:= '';
  repeat
    Result:= DIGITS.Chars[pValue mod Length(DIGITS)] + Result;
    pValue:= pValue div Length(DIGITS);
  until pValue = 0;
end;

{ the separators of the files cannot stand inside a field }
function Field(const pText: string): string;
begin
  Result:= pText.Replace(SEP, '/').Replace(#13, ' ').Replace(#10, ' ');
end;

{ the same letters as isWord in the script }
function IsWordChar(pChar: Char): Boolean;
begin
  case pChar of
    '0'..'9', 'A'..'Z', '_', 'a'..'z': Result:= True;
    #$00D7, #$00F7, #$2000..#$2BFF, #$3000..#$303F: Result:= False;
  else
    Result:= pChar >= #$00C0;
  end;
end;

constructor TWordIndex.Create;
begin
  inherited Create;
  FWords:= TObjectDictionary<string, TWordRow>.Create([doOwnsValues]);
end;

destructor TWordIndex.Destroy;
begin
  FWords.Free;
  inherited Destroy;
end;

{ a number is twice the distance from the entry before, plus 1 when the word stands in the summary, to the base 36 }
procedure TWordIndex.AddWord(const pWord: string; pEntry: Integer; pInSummary: Boolean);
begin
  var Row: TWordRow;
  if not FWords.TryGetValue(pWord, Row) then
  begin
    Row:= TWordRow.Create;
    FWords.Add(pWord, Row);
  end;
  if Row.Last = pEntry then
    Exit;
  if Row.Count > 0 then
    Row.Text.Append(' ');
  Row.Text.Append(Base36((pEntry - Max(Row.Last, 0)) * 2 + Ord(pInSummary)));
  Row.Last:= pEntry;
  Inc(Row.Count);
end;

procedure TWordIndex.AddText(const pText: string; pEntry: Integer; pInSummary: Boolean);
begin
  var S:= pText.ToLowerInvariant + ' ';
  var From:= 0;
  for var At:= 0 to Length(S) - 1 do
    if not IsWordChar(S.Chars[At]) then
    begin
      if At - From >= MIN_WORD then
        AddWord(S.Substring(From, At - From), pEntry, pInSummary);
      From:= At + 1;
    end;
end;

function TWordIndex.Rows(pMost: Integer; out pCommon: TArray<string>): TArray<string>;
begin
  var Sorted:= FWords.Keys.ToArray;
  TArray.Sort<string>(Sorted, TComparer<string>.Construct(
    function(const pLeft, pRight: string): Integer
    begin
      Result:= CompareStr(pLeft, pRight);
    end));
  pCommon:= nil;
  var Kept:= TList<string>.Create;
  try
    for var S in Sorted do
      if FWords[S].Count > pMost then
        pCommon:= pCommon + [S]
      else
        Kept.Add(S + SEP + FWords[S].Text.ToString);
    Result:= Kept.ToArray;
  finally
    Kept.Free;
  end;
end;

function MemberDeclaration(const pMember: TSiteMember): string;
begin
  var Sig:= pMember.Signature.Trim;
  if (Sig <> '') and not CharInSet(Sig[1], ['(', ':', '[', '=']) then
    Sig:= ': ' + Sig;
  Result:= (if pMember.IsClassMethod then 'class ' else '') + pMember.Kind + ' ' + pMember.Name + Sig;
end;

function OwnText(const pXml: string): string;
begin
  Result:= if pXml.Contains(GENERATED_ITEM) then PlainDocText(TRegEx.Replace(pXml, RE_GENERATED, '')) else PlainDocText(pXml);
end;

{ the doc text after the summary, without what the engine generated }
function RestText(const pDoc: TSiteDoc): string;
begin
  var Parts:= TStringBuilder.Create;
  try
    for var P in pDoc.Params do
      if not P.Desc.StartsWith(GENERATED_ITEM) and (P.Desc.Trim <> '') then
        Parts.Append(' ').Append(P.Name).Append(': ').Append(OwnText(P.Desc));
    Parts.Append(' ').Append(OwnText(pDoc.Returns));
    for var X in pDoc.Exceptions do
      if not X.Desc.StartsWith(GENERATED_ITEM) and (X.Desc.Trim <> '') then
        Parts.Append(' ').Append(X.Name).Append(': ').Append(OwnText(X.Desc));
    for var S in [pDoc.Remarks, pDoc.Example, pDoc.Since] do
      Parts.Append(' ').Append(OwnText(S));
    Result:= TRegEx.Replace(Parts.ToString, '\s+', ' ').Trim;
  finally
    Parts.Free;
  end;
end;

{ a declaration on one line, cut when it is long }
function ShortLine(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\s+', ' ').Trim;
  if Length(Result) > DECLARATION_CHARS then
    Result:= Result.Substring(0, DECLARATION_CHARS).TrimRight + '...';
end;

constructor TSiteSearchBuilder.Create;
begin
  inherited Create;
  FPages:= TList<TPageRow>.Create;
  FEntries:= TList<TEntry>.Create;
  FKinds:= TList<string>.Create;
  FFiles:= TList<TSiteSearchFile>.Create;
end;

destructor TSiteSearchBuilder.Destroy;
begin
  FFiles.Free;
  FKinds.Free;
  FEntries.Free;
  FPages.Free;
  inherited Destroy;
end;

{ one letter stands for a kind; the index knows about half as many kinds as there are letters }
function TSiteSearchBuilder.KindNo(const pKind: string): Integer;
begin
  Result:= FKinds.IndexOf(pKind);
  if Result < 0 then
    Result:= FKinds.Add(pKind);
  Result:= Min(Result, Length(LETTERS) - 1);
end;

procedure TSiteSearchBuilder.AddEntry(const pName, pReference, pDeclaration: string; const pDoc: TSiteDoc);
begin
  var E:= Default(TEntry);
  E.Name:= Field(pName);
  E.Reference:= pReference;
  E.Shown:= OwnText(pDoc.Summary);
  { a text taken over from a base is found at the base }
  if pDoc.InheritedFrom = '' then
  begin
    E.Summary:= E.Shown;
    E.Rest:= RestText(pDoc);
    E.Shown:= (E.Summary + ' ' + E.Rest).Trim;
  end;
  if E.Shown = '' then
    E.Shown:= ShortLine(pDeclaration);
  FEntries.Add(E);
end;

function TSiteSearchBuilder.AddPage(const pName, pQName, pKind, pUrl: string; pUnitPage: Integer; const pDoc: TSiteDoc): Integer;
begin
  var P: TPageRow;
  P.QName:= Field(pQName);
  P.Kind:= KindNo(pKind);
  { most files are named after the page: then one letter is enough }
  P.Url:= if pUrl = SITE_UNITS_DIR + '/' + SiteSlug(P.QName) + '.html' then SITE_UNITS_DIR.Chars[0]
    else if pUrl = SITE_TYPES_DIR + '/' + SiteSlug(P.QName) + '.html' then SITE_TYPES_DIR.Chars[0] else pUrl;
  P.UnitPage:= pUnitPage;
  Result:= FPages.Add(P);
  AddEntry(pName, '*' + Base36(Result), '', pDoc);
end;

procedure TSiteSearchBuilder.AddMember(pPage: Integer; const pPageQName: string; const pMember: TSiteMember);
begin
  { the script builds the anchor from the name; what follows is the number of an overload }
  var Overloaded:= pMember.Anchor.Substring(Length(SITE_ANCHOR_PREFIX + SiteSlug(pMember.Name)));
  var Own:= if pMember.QName = pPageQName + '.' + pMember.Name then '' else '=' + Field(pMember.QName);
  AddEntry(pMember.Name, LETTERS.Chars[KindNo(pMember.Kind)] + Base36(pPage) + Overloaded + Own, MemberDeclaration(pMember), pMember.Doc);
end;

{ the entries by name; the entries of one name stay in page order, pages first }
function TSiteSearchBuilder.Sorted: TArray<Integer>;
begin
  var Keys:= TArray<string>(nil);
  SetLength(Keys, FEntries.Count);
  SetLength(Result, FEntries.Count);
  for var I:= 0 to High(Result) do
  begin
    Result[I]:= I;
    Keys[I]:= FEntries[I].Name.ToLowerInvariant;
  end;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const pLeft, pRight: Integer): Integer
    begin
      Result:= CompareStr(Keys[pLeft], Keys[pRight]);
      if Result = 0 then
        Result:= CompareStr(FEntries[pLeft].Name, FEntries[pRight].Name);
      if Result = 0 then
        Result:= Ord(FEntries[pRight].Reference.StartsWith('*')) - Ord(FEntries[pLeft].Reference.StartsWith('*'));
      if Result = 0 then
        Result:= pLeft - pRight;
    end));
end;

{ adds pRows as files of at most pMaxChars (one row at least); returns the number of the first row of each }
function TSiteSearchBuilder.AddParts(const pKind: string; const pRows: TArray<string>; pMaxChars: Integer): TArray<Integer>;
begin
  Result:= nil;
  var SB:= TStringBuilder.Create;
  try
    var From:= 0;
    while From < Length(pRows) do
    begin
      SB.Clear;
      SB.Append(pRows[From]);
      var Next:= From + 1;
      while (Next < Length(pRows)) and (SB.Length + Length(pRows[Next]) < pMaxChars) do
      begin
        SB.Append(LF).Append(pRows[Next]);
        Inc(Next);
      end;
      var F: TSiteSearchFile;
      F.Name:= pKind + '-' + IntToStr(Length(Result)) + '.js';
      F.Text:= 'DL_SEARCH.part("' + pKind + '",' + IntToStr(Length(Result)) + ',' + JsonString(SB.ToString) + ');' + LF;
      FFiles.Add(F);
      Result:= Result + [From];
      From:= Next;
    end;
  finally
    SB.Free;
  end;
end;

function TSiteSearchBuilder.NameRows(const pOrder: TArray<Integer>): TArray<string>;
begin
  var Rows:= TList<string>.Create;
  var SB:= TStringBuilder.Create;
  try
    for var I:= 0 to High(pOrder) do
    begin
      var E:= FEntries[pOrder[I]];
      if (I = 0) or (E.Name <> FEntries[pOrder[I - 1]].Name) then
      begin
        if I > 0 then
          Rows.Add(SB.ToString);
        SB.Clear;
        SB.Append(E.Name);
      end;
      SB.Append(SEP).Append(E.Reference);
    end;
    if SB.Length > 0 then
      Rows.Add(SB.ToString);
    Result:= Rows.ToArray;
  finally
    SB.Free;
    Rows.Free;
  end;
end;

function TSiteSearchBuilder.WordRows(const pOrder: TArray<Integer>; out pCommon: TArray<string>): TArray<string>;
begin
  var Words:= TWordIndex.Create;
  try
    var Texts:= 0;
    for var I:= 0 to High(pOrder) do
    begin
      var E:= FEntries[pOrder[I]];
      Words.AddText(E.Summary, I, True);
      Words.AddText(E.Rest, I, False);
      Inc(Texts, Ord((E.Summary <> '') or (E.Rest <> '')));
    end;
    Result:= Words.Rows(Max(COMMON_MIN, Texts div COMMON_SHARE), pCommon);
  finally
    Words.Free;
  end;
end;

{ the pages ask for the files of this version, so a browser never mixes them with those of an older site }
function VersionOf(const pFiles: TArray<TSiteSearchFile>): string;
begin
  var Hash:= THashSHA2.Create;
  for var F in pFiles do
    Hash.Update(F.Text);
  Result:= Hash.HashAsString.Substring(0, VERSION_CHARS).ToLowerInvariant;
end;

function TSiteSearchBuilder.Files: TArray<TSiteSearchFile>;
begin
  FFiles.Clear;
  var Order:= Sorted;
  var Rows: TArray<string>;
  SetLength(Rows, FPages.Count);
  for var I:= 0 to High(Rows) do
    Rows[I]:= FPages[I].QName + SEP + LETTERS.Chars[FPages[I].Kind] + SEP + Field(FPages[I].Url) + SEP +
      (if FPages[I].UnitPage < 0 then '' else Base36(FPages[I].UnitPage));
  var PageFiles:= Length(AddParts('pages', Rows, START_CHARS));
  var NameFiles:= Length(AddParts('names', NameRows(Order), START_CHARS));
  SetLength(Rows, Length(Order));
  for var I:= 0 to High(Order) do
    Rows[I]:= FEntries[Order[I]].Shown;
  var TextFirst: TArray<string>:= nil;
  for var N in AddParts('texts', Rows, TEXT_CHARS) do
    TextFirst:= TextFirst + [IntToStr(N)];
  var Common: TArray<string>;
  Rows:= WordRows(Order, Common);
  var WordFirst: TArray<string>:= nil;
  for var N in AddParts('words', Rows, WORD_CHARS) do
    WordFirst:= WordFirst + [Rows[N].Substring(0, Rows[N].IndexOf(SEP))];
  var Kinds:= '';
  for var K:= 0 to Min(FKinds.Count, Length(LETTERS)) - 1 do
    Kinds:= Kinds + (if K = 0 then '' else ',') + '"' + LETTERS.Chars[K] + '":' + JsonString(FKinds[K]);

  var Head: TSiteSearchFile;
  Head.Name:= 'index.js';
  Head.Text:= 'DL_SEARCH.index({"v":"' + VersionOf(FFiles.ToArray) + '","pages":' + IntToStr(PageFiles) +
    ',"names":' + IntToStr(NameFiles) + ',"kinds":{' + Kinds + '},' + LF + '"texts":[' + string.Join(',', TextFirst) + '],' + LF +
    '"words":' + JsonList(WordFirst) + ',' + LF + '"common":' + JsonList(Common) + '});' + LF;
  Result:= [Head] + FFiles.ToArray;
end;

{ plain text as a doc text; other characters stay as they are, because PlainSummary reads no numbers }
function AsDocText(const pText: string): string;
begin
  Result:= pText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;');
end;

function SearchKindOf(const pPage: TSiteWikiPage): string;
begin
  Result:= if pPage.SearchKind <> '' then pPage.SearchKind else 'area';
end;

function SiteSearchFiles(pModel: TSiteModel; const pWikiPages: TArray<TSiteWikiPage>): TArray<TSiteSearchFile>;
begin
  var Builder:= TSiteSearchBuilder.Create;
  var Numbers:= TDictionary<TSitePage, Integer>.Create;
  try
    for var P in pModel.Pages do
    begin
      var UnitPage:= -1;
      if P.PageKind = spkType then
      begin
        var Owner:= pModel.Find(P.UnitQName);
        if not Assigned(Owner) or not Numbers.TryGetValue(Owner, UnitPage) then
          UnitPage:= -1;
      end;
      var No:= Builder.AddPage(P.Name, P.QName, P.Kind, P.Url, UnitPage, P.Doc);
      Numbers.Add(P, No);
      for var M in P.Members do
        if pModel.Find(M.QName) = nil then
          Builder.AddMember(No, P.QName, M);
    end;
    for var W in pWikiPages do
      if W.SearchName <> '' then
      begin
        var Doc:= Default(TSiteDoc);
        { the first paragraph is a part of the body }
        if W.SearchBody <> '' then
          Doc.Remarks:= AsDocText(W.SearchBody)
        else
          Doc.Summary:= AsDocText(W.SearchText);
        Builder.AddPage(W.SearchName, W.SearchName, SearchKindOf(W), W.Url, -1, Doc);
      end;
    Result:= Builder.Files;
  finally
    Numbers.Free;
    Builder.Free;
  end;
end;

function SearchIndexJson(pModel: TSiteModel; const pWikiPages: TArray<TSiteWikiPage>): string;

  function Entry(const pName, pQName, pKind, pUrl, pSummary: string): string;
  begin
    Result:= '{"n":' + JsonString(pName) + ',"q":' + JsonString(pQName) + ',"k":' + JsonString(pKind) +
      ',"u":' + JsonString(pUrl) + ',"s":' + JsonString(PlainSummary(pSummary, SUMMARY_CHARS)) + '}';
  end;

begin
  var SB:= TStringBuilder.Create;
  try
    SB.Append('[');
    var First:= True;
    for var W in pWikiPages do
      if W.SearchName <> '' then
      begin
        SB.Append(if First then LF else ',' + LF).Append(Entry(W.SearchName, W.SearchName, SearchKindOf(W), W.Url, AsDocText(W.SearchText)));
        First:= False;
      end;
    for var P in pModel.Pages do
    begin
      SB.Append(if First then LF else ',' + LF).Append(Entry(P.Name, P.QName, P.Kind, P.Url, P.Doc.Summary));
      First:= False;
      for var M in P.Members do
        if pModel.Find(M.QName) = nil then
          SB.Append(',').Append(LF).Append(Entry(M.Name, M.QName, M.Kind, P.Url + '#' + M.Anchor, M.Doc.Summary));
    end;
    SB.Append(LF).Append(']').Append(LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function IsSearchFile(const pName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pName, '^(?:index|(?:pages|names|texts|words)-\d+)\.js$', [roIgnoreCase]);
end;

end.