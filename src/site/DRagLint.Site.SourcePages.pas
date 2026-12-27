unit DRagLint.Site.SourcePages;

{ The source page of a unit for `site --source`: the highlighted text with an anchor per line (L12), each name the index
  resolves linked to its entry in the reference, or to its line when it has none (a private member, a local routine). Locals
  and parameters are not linked. }

interface

uses
  System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Site.Model
  , DRagLint.Site.Source
  ;

const
  /// <summary>The folder of the source pages, relative to the site root.</summary>
  SITE_SOURCE_DIR = 'source';

type
  /// <summary>Builds the source pages of one site.</summary>
  /// <remarks>Opens the index of its own, read-only. Not thread-safe.</remarks>
  TSiteSourcePages = class  // dl:ok instability@e240 -- REVIEWED 2026-12-25: a builder with one user, the site generator
  strict private
    FModel: TSiteModel;
    FQuery: TFDQuery;
    FSources: TSiteSources;
    FPages: TDictionary<string, string>;
    FLinks: TDictionary<string, string>;
    FTargets: TDictionary<string, string>;
    procedure ReadLinks(const APath: string);
    procedure ReadDeclarations(const APath: string);
    function LinkAt(ALine, AColumn: Integer; const AName: string): string;
  public
    /// <summary>Finds the units whose source can be shown.</summary>
    /// <param name="ADbPath">The index file.</param>
    /// <param name="AModel">The loaded pages; must outlive this object.</param>
    constructor Create(const ADbPath: string; const AModel: TSiteModel);
    /// <summary>Closes the index.</summary>
    destructor Destroy; override;
    /// <summary>The source page of a file, relative to the site root.</summary>
    /// <param name="APath">The path as the index holds it.</param>
    /// <returns>'' when the file has no unit page, is gone or changed after it was indexed.</returns>
    function UrlOf(const APath: string): string;
    /// <summary>The highlighted text of a file that has a source page.</summary>
    /// <param name="APath">The path as the index holds it.</param>
    /// <returns>HTML lines for a pre element of a page in SITE_SOURCE_DIR.</returns>
    function Text(const APath: string): string;
  end;

implementation

uses
  Data.DB
  , System.SysUtils
  , DRagLint.Core.Interfaces
  , DRagLint.Storage.SQLite
  ;

const
  UP = '../';
  NOT_LINKED = '(''local_var'', ''param'', ''unit'')';
  { MIN: a call with several certain targets always gets the same one }
  SQL_LINKS = 'SELECT x.start_line, x.start_col, x.name_text, x.target, s.name, s.start_line AS target_line, f.path FROM (' +
    'SELECT r.id, r.start_line, r.start_col, r.name_text, COALESCE((SELECT MIN(e.target_symbol_id) FROM call_edges e ' +
    'WHERE e.ref_id = r.id AND e.confidence = ''certain''), r.symbol_id) AS target FROM refs r WHERE r.file_id = ' +
    '(SELECT id FROM files WHERE path = :path)) x JOIN symbols s ON s.id = x.target JOIN files f ON f.id = s.file_id ' +
    'WHERE s.kind NOT IN ' + NOT_LINKED + ' ORDER BY x.id';
  SQL_DECLARATIONS = 'SELECT id, name, start_line FROM symbols WHERE file_id = (SELECT id FROM files WHERE path = :path) ' +
    'AND kind NOT IN ' + NOT_LINKED + ' ORDER BY id';

function PlaceKey(ALine, AColumn: Integer; const AName: string): string;
begin
  Result:= Format('%d:%d:%s', [ALine, AColumn, LowerCase(AName)]);
end;

{ the names used in the file; the first target of a place wins }
procedure TSiteSourcePages.ReadLinks(const APath: string);
begin
  FQuery.SQL.Text:= SQL_LINKS;
  FQuery.ParamByName('path').AsWideString:= APath;
  FQuery.Open;
  try
    var LLine: TField:= FQuery.FieldByName('start_line');
    var LColumn: TField:= FQuery.FieldByName('start_col');
    var LText: TField:= FQuery.FieldByName('name_text');
    var LTarget: TField:= FQuery.FieldByName('target');
    var LTargetName: TField:= FQuery.FieldByName('name');
    var LTargetLine: TField:= FQuery.FieldByName('target_line');
    var LTargetPath: TField:= FQuery.FieldByName('path');
    while not FQuery.Eof do
    begin
      var LName: string:= LText.AsWideString;
      { a dotted name is linked at its last part, where the declaration's own name stands }
      var LOffset: Integer:= LName.LastIndexOf('.') + 1;
      var LUrl: string:= FModel.UrlOfSymbol(LTarget.AsLargeInt);
      if LUrl = '' then
      begin
        LUrl:= UrlOf(LTargetPath.AsWideString);
        if LUrl <> '' then LUrl:= LUrl + '#L' + LTargetLine.AsWideString;
      end;
      if (LUrl <> '') and SameText(LName.Substring(LOffset), LTargetName.AsWideString) then
        FLinks.TryAdd(PlaceKey(LLine.AsInteger, LColumn.AsInteger + LOffset, LName.Substring(LOffset)), LUrl);
      FQuery.Next;
    end;
  finally
    FQuery.Close;
  end;
end;

{ the declarations in the file that have an entry in the reference }
procedure TSiteSourcePages.ReadDeclarations(const APath: string);
begin
  FQuery.SQL.Text:= SQL_DECLARATIONS;
  FQuery.ParamByName('path').AsWideString:= APath;
  FQuery.Open;
  try
    var LId: TField:= FQuery.FieldByName('id');
    var LName: TField:= FQuery.FieldByName('name');
    var LLine: TField:= FQuery.FieldByName('start_line');
    while not FQuery.Eof do
    begin
      var LUrl: string:= FModel.UrlOfSymbol(LId.AsLargeInt);
      if LUrl <> '' then
        FTargets.TryAdd(PlaceKey(LLine.AsInteger, 0, LName.AsWideString), LUrl);
      FQuery.Next;
    end;
  finally
    FQuery.Close;
  end;
end;

function TSiteSourcePages.LinkAt(ALine, AColumn: Integer; const AName: string): string;
begin
  if not FLinks.TryGetValue(PlaceKey(ALine, AColumn, AName), Result) and
    not FTargets.TryGetValue(PlaceKey(ALine, 0, AName), Result) then Exit('');
  Result:= UP + Result;
end;

constructor TSiteSourcePages.Create(const ADbPath: string; const AModel: TSiteModel);
begin
  inherited Create;
  FModel:= AModel;
  { FSources keeps the store alive }
  var LStore: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(ADbPath);
  FQuery:= TFDQuery.Create(nil);
  FQuery.Connection:= (LStore as TSQLiteSymbolStore).GetConnection;
  FSources:= TSiteSources.Create(LStore);
  FPages:= TDictionary<string, string>.Create;
  FLinks:= TDictionary<string, string>.Create;
  FTargets:= TDictionary<string, string>.Create;
  for var LPage: TSitePage in AModel.Pages do
  begin
    var LHasText: Boolean:= Length(FSources.Lines(LPage.FileName)) > 0;
    if LHasText and (LPage.PageKind = spkUnit) then
      FPages.AddOrSetValue(LowerCase(LPage.FileName), SITE_SOURCE_DIR + LPage.Url.Substring(LPage.Url.IndexOf('/')));
  end;
end;

destructor TSiteSourcePages.Destroy;
begin
  FTargets.Free;
  FLinks.Free;
  FPages.Free;
  FQuery.Free;
  FSources.Free;
  inherited Destroy;
end;

function TSiteSourcePages.UrlOf(const APath: string): string;
begin
  if not FPages.TryGetValue(LowerCase(APath), Result) then Result:= '';
end;

function TSiteSourcePages.Text(const APath: string): string;
begin
  FLinks.Clear;
  FTargets.Clear;
  ReadLinks(APath);
  ReadDeclarations(APath);
  Result:= HighlightSource(FSources.Lines(APath), LinkAt);
end;

end.
