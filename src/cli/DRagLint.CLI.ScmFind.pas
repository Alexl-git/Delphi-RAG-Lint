unit DRagLint.CLI.ScmFind;

{ `query --scm` and `query --pattern`: picks the files, sets the conditional defines up as `lint` does, runs
  DRagLint.Query.ScmFind and prints the places. }

interface

uses
  DRagLint.CLI.Common;

/// <summary>Runs `query --scm "<query>" | --pattern <p> [--name <n>]` over one unit or over the units of the indexes given.</summary>
/// <param name="pArgs">The parsed arguments; ScmQuery or ScmPattern is set.</param>
/// <returns>0 = places printed; 1 = none; 2 = wrong usage, a query that does not compile, an index that cannot be read, or no
/// place found while files could not be read.</returns>
/// <remarks>The index is opened read-only and gives the list of files; the files are read and parsed as they are now. A --scm value that begins with @
/// names a file that holds the query. Everything but the answer goes to stderr.</remarks>
function DoQueryScm(const pArgs: TArgs): Integer;

implementation

uses
  System.SysUtils
, System.IOUtils
, System.StrUtils
, System.JSON
, System.Generics.Collections
, DRagLint.CLI.ConsumerDbs
, DRagLint.CLI.LintRun
, DRagLint.CLI.Support
, DRagLint.Core.Encoding
, DRagLint.Core.Interfaces
, DRagLint.Core.JsonFile
, DRagLint.Core.Model
, DRagLint.Diagnostics.ParseCache
, DRagLint.Index.PPUnitSource
, DRagLint.Lint.QueryRules
, DRagLint.Preprocess.Types
, DRagLint.Query.Regions
, DRagLint.Query.ScmFind
  ;

const
  VERB = 'query';
  EXIT_FOUND = 0;
  EXIT_NONE = 1;
  EXIT_USAGE = 2;
  FILES_NAMED = 5; { of the files that could not be read or parsed }

function Refuse(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: query: ', pWhy);
  Result:= EXIT_USAGE;
end;

{ The search the arguments ask for; False with pError set. }
function SearchOf(const pArgs: TArgs; out pSearch: TScmSearch; out pError: string): Boolean;
begin
  pSearch:= Default(TScmSearch);
  pError:= '';
  if (pArgs.ScmQuery <> '') and (pArgs.ScmPattern <> '') then pError:= 'give --scm or --pattern, not both'
  else if (pArgs.ScmQuery <> '') and (pArgs.Name <> '') then pError:= '--name goes with --pattern; in a --scm query write (#eq? @x "<name>")'
  else if pArgs.ScmPattern <> '' then Exit(TryScmPattern(pArgs.ScmPattern, pArgs.Name, pSearch, pError))
  else if not pArgs.ScmQuery.StartsWith('@') then pSearch.Query:= pArgs.ScmQuery
  else
  begin
    var Source: string:= pArgs.ScmQuery.Substring(1);
    try
      pSearch.Query:= TSourceFile.ReadAllText(Source);
    except
      on E: Exception do pError:= Format('the query file %s cannot be read: %s', [Source, E.Message]);
    end;
  end;
  Result:= pError = '';
end;

{ The indexes of the run: the --db list, or the own index of --project without the library. }
function DbsOf(const pArgs: TArgs): TArray<string>;
begin
  if Length(pArgs.DbPaths) > 0 then Exit(pArgs.DbPaths);
  Result:= nil;
  if pArgs.ProjectPath = '' then Exit;
  var Libraries: TArray<string>:= ManifestLibraryDbs;
  for var Db: string in ResolveConsumerDbs(pArgs) do
    if FileExists(Db) and not IsLibrarySectionDb(Libraries, Db) then Result:= Result + [Db];
end;

{ The Delphi files of the indexes that --in lets through, each once; False = the refusal is printed. }
function FilesOfIndexes(const pArgs: TArgs; const pDbs: TArray<string>; out pFiles: TArray<string>): Boolean;
begin
  pFiles:= nil;
  var Seen: THashSet<string>:= THashSet<string>.Create;
  try
    for var Db: string in pDbs do
    begin
      var Ok: Boolean;
      var Store: ISymbolStore:= OpenReadOnlyStore(Db, Ok);
      if not Ok then
      begin
        StaleDbRefusesRun(pArgs, VERB, Db);
        Exit(False);
      end;
      for var Stamp: TFileStamp in Store.GetAllFileStamps do
        if RegionFileMatches(Stamp.Path, '') and ((pArgs.InFile = '') or RegionFileMatches(Stamp.Path, pArgs.InFile)) and
          Seen.Add(Stamp.Path.ToLower) then pFiles:= pFiles + [Stamp.Path];
    end;
  finally
    Seen.Free;
  end;
  Result:= pFiles <> nil;
  if not Result then
    Refuse(if pArgs.InFile = '' then 'the index holds no Delphi source file' else Format('no Delphi source file of the index matches --in %s', [pArgs.InFile]));
end;

{ The files to search: the one --in names, else those of the indexes; False = the refusal is printed. }
function FilesOf(const pArgs: TArgs; const pDbs: TArray<string>; out pFiles: TArray<string>): Boolean;
begin
  pFiles:= nil;
  Result:= False;
  if (pArgs.InFile <> '') and FileExists(pArgs.InFile) then
  begin
    Result:= RegionFileMatches(pArgs.InFile, '');
    if Result then pFiles:= [ExpandFileName(pArgs.InFile)]
    else Refuse('--in takes a .pas, .dpr, .dpk or .inc file: ' + pArgs.InFile);
  end
  else if pDbs <> nil then Result:= FilesOfIndexes(pArgs, pDbs, pFiles)
  else if pArgs.InFile = '' then Refuse('give --in <unit>, --db <file.sqlite> or --project <x.dproj>')
  else Refuse('there is no file ' + pArgs.InFile + '; to pick files of an index by name or mask, add --db');
end;

{ Inactive conditional branches are blank for the search, with the defines `lint` uses for the same files. }
procedure SetUpDefines(const pArgs: TArgs; const pDbs: TArray<string>);
begin
  var Profile: TDefineProfile:= ResolveIndexProfile(pArgs.ProjectPath, pArgs.CheckPlatform, '');
  TAstParseCache.SetPreprocess(not pArgs.NoPreprocess, Profile);
  InstallFileProfileResolver(pArgs, pDbs, Profile);
  if not pArgs.NoPreprocess then InstallPPUnitSource(Profile, pDbs, [LintLibraryDb(pArgs)]);
end;

procedure NoteFiles(const pWhat: string; const pFiles: TArray<string>);
begin
  if pFiles = nil then Exit;
  Writeln(ErrOutput, Format('NOTE: %d file(s) %s', [Length(pFiles), pWhat]));
  for var I: Integer:= 0 to High(pFiles) do
  begin
    if I = FILES_NAMED then
    begin
      Writeln(ErrOutput, '  ...');
      Break;
    end;
    Writeln(ErrOutput, '  ', pFiles[I]);
  end;
end;

procedure WriteJson(const pArgs: TArgs; const pSearch: TScmSearch; const pReport: TScmReport; pShown: Integer);
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    if pArgs.ScmPattern <> '' then Doc.AddPair('pattern', pArgs.ScmPattern.ToLower);
    if pArgs.Name <> '' then Doc.AddPair('name', pArgs.Name);
    Doc.AddPair('query', pSearch.Query);
    if pSearch.Inside <> '' then Doc.AddPair('inside', pSearch.Inside);
    Doc.AddPair('files_searched', TJSONNumber.Create(pReport.FilesSearched));
    Doc.AddPair('files_unreadable', TJSONNumber.Create(Length(pReport.UnreadableFiles)));
    Doc.AddPair('files_with_parse_errors', TJSONNumber.Create(Length(pReport.ParseErrorFiles)));
    Doc.AddPair('total', TJSONNumber.Create(Length(pReport.Hits)));
    Doc.AddPair('omitted', TJSONNumber.Create(Length(pReport.Hits) - pShown));
    var Hits: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('hits', Hits);
    for var I: Integer:= 0 to pShown - 1 do
    begin
      var Row: TJSONObject:= TJSONObject.Create;
      Hits.AddElement(Row);
      Row.AddPair('path', pReport.Hits[I].Path);
      Row.AddPair('line', TJSONNumber.Create(pReport.Hits[I].Line));
      Row.AddPair('col', TJSONNumber.Create(pReport.Hits[I].Col));
      Row.AddPair('end_line', TJSONNumber.Create(pReport.Hits[I].EndLine));
      Row.AddPair('end_col', TJSONNumber.Create(pReport.Hits[I].EndCol));
      Row.AddPair('text', pReport.Hits[I].Text);
    end;
    Writeln(JsonDocText(Doc));
  finally
    Doc.Free;
  end;
end;

procedure WriteText(const pReport: TScmReport; pShown: Integer);
begin
  for var I: Integer:= 0 to pShown - 1 do
    Writeln(Format('%s:%d:%d  %s', [pReport.Hits[I].Path, pReport.Hits[I].Line, pReport.Hits[I].Col, pReport.Hits[I].Text]));
  Writeln(Format('%d place(s) in %d file(s); %d file(s) searched',
    [Length(pReport.Hits), pReport.FilesWithHits, pReport.FilesSearched]));
  if pShown < Length(pReport.Hits) then
    Writeln(Format('%d place(s) not shown (--limit %d)', [Length(pReport.Hits) - pShown, pShown]));
end;

function DoQueryScm(const pArgs: TArgs): Integer;
var
  Search: TScmSearch    ;
  Report: TScmReport    ;
  Files : TArray<string>;
  Error : string        ;
begin
  if not SearchOf(pArgs, Search, Error) then Exit(Refuse(Error));
  for var W: TScmWarning in ScmRuleWarnings(Search.Query) do
    Writeln(ErrOutput, Format('WARNING: line %d of the query: %s', [W.Line, W.Message]));
  if not ExplicitDbsExist(pArgs, VERB) then Exit(EXIT_USAGE);
  var Dbs: TArray<string>:= DbsOf(pArgs);
  if not FilesOf(pArgs, Dbs, Files) then Exit(EXIT_USAGE);
  SetUpDefines(pArgs, Dbs);
  try
    Report:= FindScm(Search, Files);
  except
    on E: EScmQueryError do Exit(Refuse(E.Message));
  end;
  var Shown: Integer:= Length(Report.Hits);
  if pArgs.LimitGiven and (pArgs.Limit > 0) and (pArgs.Limit < Shown) then Shown:= pArgs.Limit;
  if pArgs.AsJson then WriteJson(pArgs, Search, Report, Shown) else WriteText(Report, Shown);
  NoteFiles('could not be read, nothing is known about them', Report.UnreadableFiles);
  NoteFiles('did not parse cleanly, a place in the broken part can be missing', Report.ParseErrorFiles);
  Result:= if Report.Hits <> nil then EXIT_FOUND else if Report.UnreadableFiles <> nil then EXIT_USAGE else EXIT_NONE;
end;

end.