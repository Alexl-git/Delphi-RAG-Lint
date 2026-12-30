unit DRagLint.CLI.CodePages;

/// <summary>The code pages of an index on the command line: the rule of an index run, the line `code-pages=` with its note, and
/// `info --code-pages`.</summary>

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Core.SourcePages,
  DRagLint.Project.DefineProfile,
  System.JSON,
  System.SysUtils;

type
  /// <summary>Files of an index with one page and one origin.</summary>
  TPageGroup = record
    /// <summary>The page; 0 = ASCII.</summary>
    Page: Integer;
    /// <summary>What decided it.</summary>
    Origin: TSourcePageOrigin;
    /// <summary>How many files.</summary>
    Files: Integer;
    /// <summary>How many of them have bytes that are none of the page.</summary>
    Lossy: Integer;
  end;

  /// <summary>What an index says about the code pages of its files.</summary>
  TPageReport = record
    /// <summary>The groups, the largest first.</summary>
    Groups: TArray<TPageGroup>;
    /// <summary>Files read in the default page whose bytes contradict it.</summary>
    Contradicted: Integer;
    /// <summary>The page they look like; 0 = not known, or none contradicts.</summary>
    Hint: Integer;
    /// <summary>What Hint comes from when it is not the bytes of the files; '' = the bytes.</summary>
    HintSource: string;
    /// <summary>Files that the next index run parses again because their page is another one now.</summary>
    Owed: Integer;
    /// <summary>Rows written before 2.13, their page is not stored.</summary>
    NotStored: Integer;
    /// <summary>The project file of the index; '' = a folder or a library index, or it is gone.</summary>
    ProjectFile: string;
    /// <summary>The groups in one line, without ASCII and UTF-8.</summary>
    /// <returns>For example '1251 (dproj): 212 files; 1252 (default): 3 files, bytes look like 1251'; '' when every file is ASCII or UTF-8.</returns>
    function Line: string;
    /// <summary>The report for --json.</summary>
    /// <returns>A new object; the caller frees it or hands it over.</returns>
    function ToJson: TJSONObject;
  end;

/// <summary>Sets the rule by which this run reads its files.</summary>
/// <param name="pStore">The index of the run.</param>
/// <param name="pFolder">The folder that is indexed; '' for a project or a library.</param>
/// <param name="pBuild">The build of the project; its Dproj is '' for a folder or a library.</param>
/// <param name="pOption">The value of --codepage; '' = not given.</param>
/// <param name="pKeepStored">True: the run says nothing about the project (one file, --resolve-only), the rule of the last run stays.</param>
/// <param name="pRefusal">Why the run must not start: a page that is none; '' = it may.</param>
/// <returns>The rule holds until this is released.</returns>
function BeginIndexPages(const pStore: ISymbolStore; const pFolder: string; const pBuild: TActiveBuild; const pOption: string;
  pKeepStored: Boolean; out pRefusal: string): IInterface;

/// <summary>Stores the rule of a complete run and tells this process what the index knows now.</summary>
/// <param name="pStore">The index of the run.</param>
procedure CommitIndexPages(const pStore: ISymbolStore);

/// <summary>Reads what an index knows about the pages of its files.</summary>
/// <param name="pStore">An open index.</param>
/// <param name="pIndex">Its path, which names the project.</param>
/// <param name="pWithOwed">True: also ask the project what it declares now. Reads the files of an index made before 2.13.</param>
/// <returns>The report.</returns>
function ReadPageReport(const pStore: ISymbolStore; const pIndex: string; pWithOwed: Boolean): TPageReport;

/// <summary>The end of an index run: the line `code-pages=`, and at most one note on stderr when bytes contradict the default page.</summary>
/// <param name="pStore">The index of the run.</param>
/// <param name="pIndex">Its path.</param>
/// <param name="pIndent">Blanks before the line.</param>
procedure WriteIndexPages(const pStore: ISymbolStore; const pIndex, pIndent: string);

/// <summary>`info --code-pages`: every file that is neither ASCII nor UTF-8 with its page, what decided it and what the bytes look like.</summary>
/// <param name="pStore">An open index.</param>
/// <returns>The lines, sorted by path.</returns>
function PageFileLines(const pStore: ISymbolStore): TArray<string>;

/// <summary>The same for --json.</summary>
/// <param name="pStore">An open index.</param>
/// <returns>A new array of {path, page, source, hint, lossy}; the caller frees it or hands it over.</returns>
function PageFilesJson(const pStore: ISymbolStore): TJSONArray;

/// <summary>Before a command runs: files that no open index knows get the page of the project after --project, without one that of the settings
/// of their folder.</summary>
/// <remarks>2.14. A command such as font-replace opens no index: it took a form of a declared project for one without a page.</remarks>
procedure AnswerFromCommandLine;

implementation

uses
  DRagLint.CLI.RenewHint,
  DRagLint.CLI.Support,
  DRagLint.Core.Encoding,
  DRagLint.Core.FormText,
  DRagLint.Core.Model,
  DRagLint.Core.PageHint,
  DRagLint.Project.Settings,
  DRagLint.Project.SourcePages,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils;

type
  { ends the run when the caller lets it go }
  TPagesRun = class(TInterfacedObject)
  public
    destructor Destroy; override;
  end;

const
  UTF8_PAGE = 65001;
  UTF16_PAGES: array[0..1] of Integer = (1200, 1201);

destructor TPagesRun.Destroy;
begin
  TSourcePages.EndRun;
  inherited;
end;

procedure AnswerFromCommandLine;
const
  FIRST_ARGUMENT = 2; { ParamStr(1) is the command }
begin
  var Project: string:= '';
  for var I: Integer:= FIRST_ARGUMENT to ParamCount - 1 do
    if SameText(ParamStr(I), '--project') then Project:= ExpandFileName(ParamStr(I + 1));
  if not MatchText(ExtractFileExt(Project), ['.dproj', '.dpr', '.dpk']) or not TFile.Exists(Project) then
  begin
    AnswerFromFolders;
    Exit;
  end;
  AnswerFromFolders(
    function(const pFolder: string): TPageRule
    begin
      var Build: TActiveBuild:= ResolveIndexBuild(Project, '', '');
      Result:= ReadPageRule(TProjectSettings.ResolveAnchor(Build.Dproj, pFolder, '', ''), Build.Dproj, Build.Platform, Build.Config, '');
    end);
end;

{ The project file beside X\_D-RAG\App.sqlite, '' when there is none. }
function ProjectOfIndex(const pIndex: string): string;
begin
  Result:= '';
  if pIndex = '' then Exit;
  var Home: string:= ExtractFileDir(ExpandFileName(pIndex));
  if not SameText(ExtractFileName(Home), DRAG_HOME_DIR) then Exit;
  for var Ext: string in ['.dproj', '.dpr', '.dpk'] do
  begin
    Result:= TPath.Combine(ExtractFileDir(Home), TPath.GetFileNameWithoutExtension(pIndex) + Ext);
    if TFile.Exists(Result) then Exit;
  end;
  Result:= '';
end;

function BeginIndexPages(const pStore: ISymbolStore; const pFolder: string; const pBuild: TActiveBuild; const pOption: string;
  pKeepStored: Boolean; out pRefusal: string): IInterface;
begin
  pRefusal:= '';
  Result:= TPagesRun.Create;
  var Rule: TPageRule:= TPageRule.OfText(pStore.GetMetaValue(SOURCE_PAGES_META_KEY));
  if not pKeepStored or (pOption <> '') then
    try
      Rule:= ReadPageRule(TProjectSettings.ResolveAnchor(pBuild.Dproj, pFolder, '', ''), pBuild.Dproj, pBuild.Platform, pBuild.Config, pOption);
    except
      on E: EPageNotAccepted do pRefusal:= E.Message;
      on E: ESettingsError do Writeln(ErrOutput, SETTINGS_IGNORED_PREFIX, E.Message); { the rule of the last run stays }
    end;
  TSourcePages.BeginRun(Rule);
end;

procedure CommitIndexPages(const pStore: ISymbolStore);
begin
  pStore.SetMetaValue(SOURCE_PAGES_META_KEY, TSourcePages.RunRule.AsText);
  pStore.PublishSourcePages;
end;

function IsUnicode(pPage: Integer): Boolean;
begin
  Result:= (pPage = UTF8_PAGE) or (pPage = UTF16_PAGES[0]) or (pPage = UTF16_PAGES[1]);
end;

function FilesText(pCount: Integer): string;
begin
  Result:= if pCount = 1 then '1 file' else IntToStr(pCount) + ' files';
end;

function TPageReport.Line: string;
begin
  var Parts: TArray<string>:= nil;
  for var Group: TPageGroup in Groups do
  begin
    if (Group.Page = 0) or IsUnicode(Group.Page) then Continue;
    var Doubt: string:= '';
    if (Group.Origin = spoDefault) and (Contradicted > 0) then
      Doubt:= ', bytes ' + (if Contradicted < Group.Files then 'of ' + IntToStr(Contradicted) + ' ' else '') +
        (if Hint = 0 then 'are no Western text' else 'look like ' + IntToStr(Hint));
    var Outside: string:= if Group.Lossy > 0 then Format(', %d with bytes outside the page', [Group.Lossy]) else '';
    Parts:= Parts + [Format('%d (%s): %s%s%s', [Group.Page, Group.Origin.Word, FilesText(Group.Files), Doubt, Outside])];
  end;
  Result:= string.Join('; ', Parts);
end;

function TPageReport.ToJson: TJSONObject;
begin
  Result:= TJSONObject.Create;
  var List: TJSONArray:= TJSONArray.Create;
  Result.AddPair('groups', List);
  for var Group: TPageGroup in Groups do
  begin
    var One: TJSONObject:= TJSONObject.Create;
    List.AddElement(One);
    One.AddPair('page', TJSONNumber.Create(Group.Page));
    One.AddPair('source', Group.Origin.Word);
    One.AddPair('files', TJSONNumber.Create(Group.Files));
    if Group.Lossy > 0 then One.AddPair('lossy', TJSONNumber.Create(Group.Lossy));
  end;
  Result.AddPair('contradicted', TJSONNumber.Create(Contradicted));
  if Hint <> 0 then
  begin
    Result.AddPair('hint', TJSONNumber.Create(Hint));
    if HintSource <> '' then Result.AddPair('hint_source', HintSource);
  end;
  Result.AddPair('not_stored', TJSONNumber.Create(NotStored));
  Result.AddPair('reparse_owed', TJSONNumber.Create(Owed));
end;

{ The page of the language a project file names, 0 = none or Western. }
function LocaleHint(const pProjectFile: string; out pSource: string): Integer;
const
  FILES: array[0..2] of string = ('.dproj', '.dof', '.bdsproj');
  LOCALE_WORDS: array[0..2] of string = ('<VerInfo_Locale>\s*(\d+)', '(?m)^\s*Locale\s*=\s*(\d+)', 'Name="Locale"\s*>\s*(\d+)');
begin
  Result:= 0;
  pSource:= '';
  if pProjectFile = '' then Exit;
  for var I: Integer:= 0 to High(FILES) do
  begin
    var Name: string:= ChangeFileExt(pProjectFile, FILES[I]);
    if not TFile.Exists(Name) then Continue;
    for var Found: TMatch in TRegEx.Matches(TSourceFile.TextOrSkip(Name), LOCALE_WORDS[I], [roIgnoreCase]) do
    begin
      var Page: Integer:= PageOfLocale(StrToIntDef(Found.Groups[1].Value, 0));
      if (Page = 0) or (Page = TSourcePage.PageOfNothing) then Continue;
      pSource:= 'the language in ' + ExtractFileName(Name);
      Exit(Page);
    end;
  end;
end;

{ The page the contradicted files look like: the language of the project, else the page most of them look like, else that of this PC. }
procedure ChooseHint(const pVotes: TDictionary<Integer, Integer>; var pReport: TPageReport);
begin
  if pReport.Contradicted = 0 then Exit;
  pReport.Hint:= LocaleHint(pReport.ProjectFile, pReport.HintSource);
  if pReport.Hint <> 0 then Exit;
  var Best: Integer:= 0;
  for var Vote: TPair<Integer, Integer> in pVotes do
    if (Vote.Key > 0) and ((Vote.Value > Best) or ((Vote.Value = Best) and (Vote.Key < pReport.Hint))) then
    begin
      Best:= Vote.Value;
      pReport.Hint:= Vote.Key;
    end;
  if pReport.Hint <> 0 then Exit;
  var Machine: Integer:= TSourcePage.Machine.CodePage;
  if Machine <> TSourcePage.PageOfNothing then pReport.Hint:= Machine;
  pReport.HintSource:= if pReport.Hint = 0 then '' else 'the page of this PC';
end;

{ The build an index of a project was made for. }
function BuildOfIndex(const pStore: ISymbolStore; const pProjectFile: string): TActiveBuild;
begin
  var Typed: TIndexBuildOptions:= TIndexBuildOptions.OfMark(pStore.GetMetaValue(INDEX_BUILD_META_KEY));
  Result:= ResolveIndexBuild(pProjectFile, Typed.Platform, Typed.Config);
end;

{ Old form files whose letters stand as numbers, or inside a binary form: only their content says that they have a page. The rule of the next run
  is the one of the process. }
function CountOwedForms(const pPages: TArray<TFilePage>): Integer;
begin
  Result:= 0;
  for var F: TFilePage in pPages do
  begin
    var Bytes: TBytes;
    if not (F.Origin in [spoAscii, spoBinary]) or not F.Path.ToLower.EndsWith('.dfm') then Continue;
    if not TFile.Exists(F.Path) or not TryReadSourceBytes(F.Path, Bytes) then Continue;
    if (if IsBinaryForm(Bytes) then Length(FormInItsPage(Bytes, F.Path)) <> Length(Bytes) else TSourcePage.OfFile(F.Path, Bytes, spfIndex).CodePage <> 0) then
      Inc(Result);
  end;
end;

{ How many files the next run reads in another page. }
function CountOwed(const pStore: ISymbolStore; const pPages: TArray<TFilePage>; const pReport: TPageReport): Integer;
begin
  Result:= 0;
  if pReport.ProjectFile = '' then Exit;
  var Rule: TPageRule;
  try
    var Build: TActiveBuild:= BuildOfIndex(pStore, pReport.ProjectFile);
    Rule:= ReadPageRule(TProjectSettings.ResolveAnchor(pReport.ProjectFile, '', '', ''), pReport.ProjectFile, Build.Platform, Build.Config, '');
  except
    on ESettingsError do Exit; { the index run names the error }
  end;
  if (Rule.AsText = pStore.GetMetaValue(SOURCE_PAGES_META_KEY)) and (pReport.NotStored = 0) then Exit;
  var Known: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var F: TFilePage in pPages do
    begin
      Known.AddOrSetValue(F.Path.ToLower, True);
      if F.Origin in [spoBom, spoAscii, spoBinary, spoDirective] then Continue;
      var Declared: TDeclaredPage:= Rule.DeclaredFor(F.Path);
      if (F.Origin = spoUtf8) and (Declared.Origin <> spoFileSetting) then Continue;
      var Page: Integer:= if (Declared.Page = 0) or (Declared.Page = UTF8_PAGE) then TSourcePage.PageOfNothing else Declared.Page;
      if (F.Origin = spoUtf8) and (Declared.Page = UTF8_PAGE) then Page:= UTF8_PAGE;
      if Page <> F.Page then Inc(Result);
    end;
    if not Rule.IsDeclared or ((pReport.NotStored = 0) and not Rule.OldForms) then Exit;
    TSourcePages.BeginRun(Rule);
    try
      if Rule.OldForms then Result:= Result + CountOwedForms(pPages);
      if pReport.NotStored = 0 then Exit;
      for var Stamp: TFileStamp in pStore.GetAllFileStamps do
      begin
        var Bytes: TBytes;
        if Known.ContainsKey(Stamp.Path.ToLower) or not TFile.Exists(Stamp.Path) or not TryReadSourceBytes(Stamp.Path, Bytes) then Continue;
        if TSourcePage.OfFile(Stamp.Path, Bytes, spfIndex).CodePage <> TSourcePage.PageBefore213(Bytes) then Inc(Result);
      end;
    finally
      TSourcePages.EndRun;
    end;
  finally
    Known.Free;
  end;
end;

function ReadPageReport(const pStore: ISymbolStore; const pIndex: string; pWithOwed: Boolean): TPageReport;
begin
  Result:= Default(TPageReport);
  Result.ProjectFile:= ProjectOfIndex(pIndex);
  var Pages: TArray<TFilePage>:= pStore.GetFilePages(False);
  Result.NotStored:= pStore.CountFiles - Length(Pages);
  var Groups: TDictionary<string, TPageGroup>:= TDictionary<string, TPageGroup>.Create;
  var Votes: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
  try
    for var F: TFilePage in Pages do
    begin
      var Key: string:= Format('%d %s', [F.Page, F.Origin.Word]);
      var Group: TPageGroup;
      if not Groups.TryGetValue(Key, Group) then
      begin
        Group:= Default(TPageGroup);
        Group.Page  := F.Page;
        Group.Origin:= F.Origin;
      end;
      Inc(Group.Files);
      if F.Lossy then Inc(Group.Lossy);
      Groups.AddOrSetValue(Key, Group);
      if (F.Origin <> spoDefault) or (F.Hint = HINT_NONE) then Continue;
      Inc(Result.Contradicted);
      var Count: Integer:= 0;
      Votes.TryGetValue(F.Hint, Count);  // dl:ok function-result-ignored -- a new page starts with 0
      Votes.AddOrSetValue(F.Hint, Count + 1);
    end;
    Result.Groups:= Groups.Values.ToArray;
    TArray.Sort<TPageGroup>(Result.Groups, TComparer<TPageGroup>.Construct(
      function(const pLeft, pRight: TPageGroup): Integer
      begin
        Result:= pRight.Files - pLeft.Files;
        if Result = 0 then Result:= pLeft.Page - pRight.Page;
        if Result = 0 then Result:= Ord(pLeft.Origin) - Ord(pRight.Origin);
      end));
    ChooseHint(Votes, Result);
  finally
    Votes.Free;
    Groups.Free;
  end;
  if pWithOwed then Result.Owed:= CountOwed(pStore, Pages, Result);
end;

procedure WriteIndexPages(const pStore: ISymbolStore; const pIndex, pIndent: string);
begin
  var Report: TPageReport:= ReadPageReport(pStore, pIndex, False);
  var Line: string:= Report.Line;
  if Line <> '' then Writeln(pIndent, 'code-pages= ', Line);
  if Report.Contradicted = 0 then Exit;
  var Page: string:= if Report.Hint = 0 then '<number>' else IntToStr(Report.Hint);
  var Command: string:= if Report.ProjectFile = '' then '"source": {"codePage": "' + Page + '"} in _D-RAG\drag-lint-project.json of the folder'
    else Format('drag-lint settings set %s %s --project "%s"', [CODE_PAGE_KEY, Page, Report.ProjectFile]);
  Writeln(ErrOutput, Format('note: %s read in code page %d because the project names none, and the bytes %s. Their letters outside ASCII are ' +
    'wrong in every answer until the page is named: %s   (%d keeps it as it is and ends this note; Windows on this PC uses %d; ' +
    'the files: drag-lint info --code-pages --db "%s")',
    [FilesText(Report.Contradicted) + (if Report.Contradicted = 1 then ' is' else ' are'), TSourcePage.PageOfNothing,
     if Report.Hint = 0 then 'are no Western text' else 'look like ' + IntToStr(Report.Hint) + (if Report.HintSource = '' then '' else ' (' + Report.HintSource + ')'),
     Command, TSourcePage.PageOfNothing, TSourcePage.Machine.CodePage, pIndex]));
end;

{ True for a file that `info --code-pages` lists. }
function IsListed(const pFile: TFilePage): Boolean;
begin
  Result:= (pFile.Page <> 0) and (pFile.Origin <> spoBom) and (pFile.Origin <> spoUtf8);
end;

function PageFileLines(const pStore: ISymbolStore): TArray<string>;
begin
  Result:= nil;
  for var F: TFilePage in pStore.GetFilePages(False) do
  begin
    if not IsListed(F) then Continue;
    var Line: string:= Format('%d (%s)  %s', [F.Page, F.Origin.Word, F.Path]);
    if F.Hint > 0 then Line:= Line + '   bytes look like ' + IntToStr(F.Hint);
    if F.Hint = HINT_UNKNOWN then Line:= Line + '   bytes are no Western text';
    if F.Lossy then Line:= Line + '   has bytes outside the page';
    Result:= Result + [Line];
  end;
end;

function PageFilesJson(const pStore: ISymbolStore): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var F: TFilePage in pStore.GetFilePages(False) do
  begin
    if not IsListed(F) then Continue;
    var One: TJSONObject:= TJSONObject.Create;
    Result.AddElement(One);
    One.AddPair('path', F.Path);
    One.AddPair('page', TJSONNumber.Create(F.Page));
    One.AddPair('source', F.Origin.Word);
    if F.Hint <> HINT_NONE then One.AddPair('hint', TJSONNumber.Create(F.Hint));
    if F.Lossy then One.AddPair('lossy', TJSONBool.Create(True));
  end;
end;

end.