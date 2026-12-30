unit DRagLint.Core.IndexPages;

/// <summary>The code pages of one index run: which file has to be read, which one has to be parsed again because its page is another now,
/// and what is stored about it.</summary>
/// <remarks>Used by TIndexer alone, on the thread that admits files and stores them.</remarks>

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Core.SourcePages,
  System.Generics.Collections,
  System.SysUtils;

type
  /// <summary>Compares the page a file has now with the one it was indexed in.</summary>
  TIndexPages = class
  strict private
    FStore      : ISymbolStore;
    FStored     : TDictionary<string, TFilePage>; { lowercased path -> its row; nil until the first question }
    FNow        : TDictionary<string, TFilePage>; { files judged in this run and not stored yet }
    FRuleChanged: Boolean;
    procedure Load;
  public
    /// <summary>Reads nothing yet.</summary>
    /// <param name="pStore">The index of the run.</param>
    constructor Create(const pStore: ISymbolStore);
    /// <summary>Frees the lists; the store lives on.</summary>
    destructor Destroy; override;
    /// <summary>True when an unchanged file needs no look at its bytes: its page is stored, and the project declares what it declared at the
    /// last complete run.</summary>
    /// <param name="pPath">The full path.</param>
    /// <returns>False after a declaration changed, once for every file of an index made before 2.13, and always for a binary form that has no
    /// page of its own in a project that declares one: 2.13 did not judge its letters.</returns>
    function IsSettled(const pPath: string): Boolean;
    /// <summary>Judges the bytes of a file.</summary>
    /// <param name="pPath">The full path.</param>
    /// <param name="pBytes">Its raw bytes.</param>
    /// <returns>True when it is read as it was read for the stored rows; what is new about its page is stored then. False = parse it.</returns>
    function IsReadAsBefore(const pPath: string; const pBytes: TBytes): Boolean;
    /// <summary>Stores the page of a file whose rows are being written.</summary>
    /// <param name="pPath">The path given to IsReadAsBefore.</param>
    procedure StoreNow(const pPath: string);
  end;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Core.FormText,
  DRagLint.Core.PageHint,
  DRagLint.Parser.TextDoc;

constructor TIndexPages.Create(const pStore: ISymbolStore);
begin
  inherited Create;
  FStore:= pStore;
  FNow  := TDictionary<string, TFilePage>.Create;
end;

destructor TIndexPages.Destroy;
begin
  FNow.Free;
  FStored.Free;
  inherited;
end;

procedure TIndexPages.Load;
begin
  if FStored <> nil then Exit;
  FStored:= TDictionary<string, TFilePage>.Create;
  for var Row: TFilePage in FStore.GetFilePages(False) do FStored.AddOrSetValue(Row.Path.ToLower, Row);
  FRuleChanged:= FStore.GetMetaValue(SOURCE_PAGES_META_KEY) <> TSourcePages.RunRule.AsText;
end;

function TIndexPages.IsSettled(const pPath: string): Boolean;
begin
  Load;
  var Row: TFilePage;
  if FRuleChanged or not FStored.TryGetValue(pPath.ToLower, Row) then Exit(False);
  { 2.13 stored no page for a binary form with letters, and its row looks like the one of a form without: only the bytes tell }
  var IsBareForm: Boolean:= (Row.Origin = spoBinary) and SameText(ExtractFileExt(pPath), '.dfm');
  Result:= not IsBareForm or (TSourcePages.DeclaredFor(pPath).Page = 0);
end;

function TIndexPages.IsReadAsBefore(const pPath: string; const pBytes: TBytes): Boolean;
begin
  Load;
  var Row: TFilePage:= Default(TFilePage);
  Row.Path:= pPath;
  var IsText: Boolean:= not IsBinaryForm(pBytes) and not IsRawBytesDocExt(ExtractFileExt(pPath));
  if IsText then
  begin
    var Page: TSourcePage:= TSourcePage.OfFile(pPath, pBytes, spfIndex);
    Row.Page  := Page.CodePage;
    Row.Origin:= Page.Origin;
    if Page.Origin = spoDefault then Row.Hint:= PageHint(pBytes);
    if Page.Origin.IsDeclared then
    begin
      var FirstBad: Integer;
      Page.Text(pBytes, FirstBad);  // dl:ok function-result-ignored -- only whether a byte is outside the page is asked for
      Row.Lossy:= FirstBad >= 0;
    end;
  end
  else
  begin
    Row.Origin:= spoBinary;
    var Declared: TDeclaredPage:= TSourcePages.DeclaredFor(pPath);
    if IsBinaryForm(pBytes) and (Length(FormInItsPage(pBytes, pPath)) <> Length(pBytes)) then { UTF-16 is longer }
    begin
      Row.Page  := Declared.Page;
      Row.Origin:= Declared.Origin;
    end;
  end;
  var Key: string:= pPath.ToLower;
  FNow.AddOrSetValue(Key, Row);
  var Old: TFilePage;
  var IsKnown: Boolean:= FStored.TryGetValue(Key, Old);
  if not IsKnown then Old.Page:= if IsText then TSourcePage.PageBefore213(pBytes) else 0;
  Result:= Old.Page = Row.Page;
  if Result and IsKnown and (Old.Origin = Row.Origin) and (Old.Hint = Row.Hint) and (Old.Lossy = Row.Lossy) then FNow.Remove(Key);
end;

procedure TIndexPages.StoreNow(const pPath: string);
begin
  var Row: TFilePage;
  if not FNow.TryGetValue(pPath.ToLower, Row) then Exit;
  FStore.RecordFilePage(Row);
  FStored.AddOrSetValue(pPath.ToLower, Row); { --watch asks again }
  FNow.Remove(pPath.ToLower);
end;

end.