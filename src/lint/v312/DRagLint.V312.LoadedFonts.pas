unit DRagLint.V312.LoadedFonts;

{ drag-lint 2.12 -- lane FONTSIZE312: the fonts a program brings along: a font file in a resource ($R), or one it loads with AddFontResource. Looks
  in the program files and in the units that call such a routine. Whether the files may go out is the matter of font-file-shipped. }

interface

uses
  DRagLint.V270.Support;

/// <summary>The fonts the program loads itself.</summary>
/// <param name="pIndex">The index of the project.</param>
/// <returns>Family names, read from the font files where these are there, else from the list of known font files.</returns>
function LoadedFontNames(const pIndex: TIndexReader): TArray<string>;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DRagLint.Core.NameRegEx,
  DRagLint.Core.Encoding,
  DRagLint.Report.FontCode,
  DRagLint.Report.FontFile,
  DRagLint.Report.FontOrigin;

const
  SQL_FILES = 'SELECT path FROM files WHERE LOWER(path) LIKE ''%.dpr'' UNION SELECT f.path FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE LOWER(r.name_text) LIKE ''addfont%resource%''';
  RESOURCE = '(?i)(?:\{|\(\*)\$R(?:ESOURCE)?\s+([^}*]+?)\s*(?:\}|\*\))';
  QUOTED_OR_PLAIN = '''[^'']+''|[^\s'']+';
  FONT_FILE = '(?i)"([^"<>|]*\.(?:ttf|otf|ttc))"|([^\s"''<>|;,=]+\.(?:ttf|otf|ttc))\b';

function Beside(const pFile, pName: string): string;
begin
  Result:= pName.DeQuotedString('''').DeQuotedString('"').Replace('\\', '\').Replace('/', '\');
  if (ExtractFileDrive(Result) = '') and not Result.StartsWith('\') then
    Result:= ExpandFileName(IncludeTrailingPathDelimiter(ExtractFileDir(pFile)) + Result);
end;

function Families(const pFonts: TArray<TFontNames>): TArray<string>;
begin
  Result:= nil;
  for var Font in pFonts do
    Result:= Result + [Font.Family];
end;

function OfFile(const pPath: string): TArray<string>;
begin
  Result:= if FileExists(pPath) then Families(ReadFontNames(TSourceFile.ReadAllBytes(pPath))) else nil;
  var Fact: TFontFact;
  if (Result = nil) and FindFontFile(pPath, Fact) then
    Result:= [Fact.Name];
end;

{ `$R Fonts.res`, `$R 'Fonts.res' 'Fonts.rc'` }
function OfResource(const pSource, pArguments: string): TArray<string>;
begin
  Result:= nil;
  var FontFiles:= TRegEx.Create(FONT_FILE);
  for var Item in TRegEx.Matches(pArguments, QUOTED_OR_PLAIN) do
  begin
    if Item.Value.Contains('*') then
      Continue;
    var Path:= Beside(pSource, Item.Value);
    if SameText(ExtractFileExt(Path), '.res') and FileExists(Path) then
      Result:= Result + Families(ReadResourceFonts(TSourceFile.ReadAllBytes(Path)));
    var Script:= ChangeFileExt(Path, '.rc');
    if FileExists(Script) then
      for var Named in FontFiles.Matches(ReadSourceFileText(Script)) do
        Result:= Result + OfFile(Beside(Script, Named.Value));
  end;
end;

function OfSource(const pPath: string): TArray<string>;
begin
  Result:= nil;
  if not FileExists(pPath) then
    Exit;
  var Text:= ReadSourceFileText(pPath);
  for var Directive in TRegEx.Matches(Text, RESOURCE) do
    Result:= Result + OfResource(pPath, Directive.Groups[1].Value);
  var Units:= TObjectList<TFontCodeUnit>.Create;
  var Constants:= TFontConstants.Create(Units);
  try
    Units.Add(TFontCodeUnit.Create(pPath, Text));
    for var Load in Units[0].FontLoads(Constants) do
      if Load.FileName <> '' then
        Result:= Result + OfFile(Beside(pPath, Load.FileName));
  finally
    Constants.Free;
    Units.Free;
  end;
end;

function LoadedFontNames(const pIndex: TIndexReader): TArray<string>;
begin
  Result:= nil;
  if not pIndex.Ready then
    Exit;
  var Query:= pIndex.Open(SQL_FILES, []);
  try
    while not Query.Eof do
    begin
      Result:= Result + OfSource(Query.Fields[0].AsString);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

end.