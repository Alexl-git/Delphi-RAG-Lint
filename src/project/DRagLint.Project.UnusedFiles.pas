unit DRagLint.Project.UnusedFiles;

/// <summary>2.14: the .pas files of a folder tree that no program, library or package compiles, each with the reason. Behind
/// `drag-lint reconcile-project --unused-files`.</summary>
/// <remarks>Read only: project files and sources are read, nothing is written. A .dproj and a .dpr / .dpk without one count as a
/// project. All conditional branches are read, so a unit that only one configuration compiles is used. What a project names
/// but its search path does not lead to is "not clear", never "unused". Each source is read once, however many projects there
/// are. Not thread-safe.</remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>What the report says of a file.</summary>
  TFileFate = (
    ffUsed,          // compiled by a project (by the one asked for, when one was named)
    ffUnused,        // no project compiles it
    ffIncluded,      // only an include directive takes it in
    ffOtherProjects, // compiled, but not by the project asked for
    ffUnclear);      // named by a project, and it is not known whether this file is meant

  /// <summary>One .pas file.</summary>
  TFoundFile = record
    /// <summary>The full path.</summary>
    Path: string;
    /// <summary>The name without folder and .pas.</summary>
    UnitName: string;
    /// <summary>What the report says of it.</summary>
    Fate: TFileFate;
    /// <summary>A short fixed word for scripts, e.g. 'nobody' or 'copy'; '' for a used file.</summary>
    Reason: string;
    /// <summary>The reason as a sentence, with the names that prove it.</summary>
    Detail: string;
  end;

  /// <summary>The answer for one folder.</summary>
  TUnusedFilesReport = record
    /// <summary>The folder looked at, without a trailing backslash.</summary>
    Folder: string;
    /// <summary>The project asked for; '' = any project of the folder counts.</summary>
    Project: string;
    /// <summary>The projects found, full paths.</summary>
    Projects: TArray<string>;
    /// <summary>Every .pas file of the folder in the order of the path.</summary>
    Files: TArray<TFoundFile>;
    /// <summary>Files and folders that could not be read.</summary>
    NotRead: TArray<string>;
    /// <summary>The files of one kind.</summary>
    /// <param name="AFate">The kind.</param>
    /// <returns>In the order of Files.</returns>
    function Those(AFate: TFileFate): TArray<TFoundFile>;
  end;

  /// <summary>Asks an index who uses a unit.</summary>
  /// <param name="AFile">The file of the unit; an index that does not have this file must answer nil.</param>
  /// <returns>Full paths of the files that name it in a uses clause.</returns>
  TUsersOfFile = reference to function(const AFile: TFoundFile): TArray<string>;

/// <summary>Looks at a folder tree.</summary>
/// <param name="AFolder">The folder; must exist. Folders that begin with a dot or two underscores, and _D-RAG, are left out.</param>
/// <param name="AProject">'' or a .dproj / .dpr / .dpk: what only the other projects compile is then ffOtherProjects.</param>
/// <param name="ALibraryFolders">The library path of Delphi: a project finds units there too.</param>
/// <returns>The report.</returns>
function FindUnusedFiles(const AFolder, AProject: string; const ALibraryFolders: TArray<string>): TUnusedFilesReport;

/// <summary>Adds what an index knows about projects outside the folder: a file that such a project uses is no longer unused.</summary>
/// <param name="AReport">The report; files that are unused, only included or not clear can become ffOtherProjects.</param>
/// <param name="AIndex">The name of the index for the reason.</param>
/// <param name="AUsers">The question to the index.</param>
procedure AddUsersOfIndex(var AReport: TUnusedFilesReport; const AIndex: string; const AUsers: TUsersOfFile);

implementation

uses
  System.Character,
  System.Classes,
  System.Generics.Defaults,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.SysUtils,
  System.Types,
  DRagLint.Core.Encoding,
  DRagLint.Index.Closure,
  DRagLint.Preprocess.Profile,
  DRagLint.Project.LegacyOptions;

const
  EXT_PAS = '.pas';
  EXT_DPROJ = '.dproj';
  EXT_DPR = '.dpr';
  EXT_DPK = '.dpk';
  { project files of other tools: they can compile a .pas, and this report does not read their rules }
  FOREIGN_PROJECTS: array[0..4] of string = ('.cbproj', '.bpr', '.bpk', '.lpi', '.lpk');
  NAMES_SHOWN = 3; { names in one reason }
  WORD_USES = 'uses';
  WORD_CONTAINS = 'contains';
  WORD_IN = 'in';
  WORD_PACKAGE = 'package';
  WORD_PROGRAM = 'program';
  WORD_LIBRARY = 'library';
  WORD_UNIT = 'unit';
  LONG_QUOTE = '''''''';

type
  { One include directive. }
  TInclude = record
    Name: string;
    InUses: Boolean; { it stands in a uses list and can hold a part of it }
  end;

  { What one source says, all conditional branches. }
  TSourceText = class
  public
    Header: string;             { the first word: unit, program, library, package; other text as it is }
    UsedNames: TArray<string>;
    Listed: TArray<string>;     { the paths after "in" }
    Includes: TArray<TInclude>;
    Comments: string;
    constructor Create(const AText: string; AAsUsesList: Boolean);
  strict private
    FText: string;
    FPos: Integer;
    FInUses: Boolean;
    FAfterDot: Boolean;
    FAfterIn: Boolean;
    procedure Directive(const ABody: string);
    procedure Comment(const AClose: string; ASkip: Integer);
    procedure Quoted;
    procedure Word;
  end;

  { A program, library or package with the folders it searches. }
  TProject = class
  public
    Path: string;
    Name: string;          { as shown: relative to the folder }
    Source: string;        { the .dpr / .dpk; '' when the .dproj has none }
    Folders: TArray<string>;
    Scopes: TArray<string>;
    Aliases: TLegacyOptions;
    Bound: TDictionary<string, string>; { unit name -> the file the project lists }
    Found: TDictionary<string, string>; { unit name -> answer of the folders }
    constructor Create;
    destructor Destroy; override;
  end;

  { One file to walk through. }
  TStep = record
    Path: string;
    AsList: Boolean;  { an include in a uses list }
    IsUnit: Boolean;  { False for an include }
    By: string;       { the file that names it }
  end;

  { A name that no folder of the project leads to. }
  TOpenName = record
    Path: string; { the file of the tree that can be meant }
    By: string;
    Project: TProject;
  end;

  TScan = class  // dl:ok god-class@b3a9, high-response@b3a9 -- REVIEWED 2026-12-29 FLOW314: one pass over one folder; the fields are its lists and the methods its steps (read, walk, judge), a split would give the lists two owners
  strict private
    FRoot: string;
    FLibrary: TArray<string>;
    FPas: TStringList;
    FProjectFiles: TStringList;
    FForeign: TStringList;
    FNotRead: TStringList;
    FTexts: TObjectDictionary<string, TSourceText>;
    FFolders: TObjectDictionary<string, TDictionary<string, string>>;
    FByName: TObjectDictionary<string, TList<string>>;
    FProjects: TObjectList<TProject>;
    FCompiled: TObjectDictionary<string, TList<TProject>>;
    FIncluded: TDictionary<string, string>; { path -> the file that includes it }
    FDoubt: TDictionary<string, string>;    { path -> reason }
    FOpen: TList<TOpenName>;
    FForeignNames: TDictionary<string, string>; { unit name -> project of another tool }
    FUsers: TObjectDictionary<string, TList<string>>; { unit name -> files of the tree that name it }
    FIncluders: TObjectDictionary<string, TList<string>>;
    procedure ReadTree(const AFolder: string);
    function TextOf(const APath: string; AAsList: Boolean): TSourceText;
    function RawText(const APath: string): string;
    function PasOf(const AFolder: string): TDictionary<string, string>;
    function InTree(const APath: string): Boolean;
    function Short(const APath: string): string;
    procedure ReadProjects;
    procedure ReadForeign;
    procedure ReadUsers;
    function LocateUnit(AProject: TProject; const AName, AFrom: string): string;
    procedure NoteOpen(AProject: TProject; const AName, ABy: string);
    procedure Follow(AProject: TProject; const AFile: string; AText: TSourceText; AQueue: TQueue<TStep>);
    procedure Walk(AProject: TProject; AQueue: TQueue<TStep>; const ADoubt: string);
    procedure WalkProject(AProject: TProject);
    procedure WalkOpen;
    function Names(AList: TList<string>): string;
    function ProjectNames(AList: TList<TProject>): string;
    function OtherFile(const AUnit, APath: string): string;
    function MeantByUsers(const AFile: TFoundFile; AUsers: TList<string>): string;
    function InComment(const AUnit: string): string;
    procedure Judge(var AFile: TFoundFile; AWanted: TProject);
    procedure JudgeUnused(var AFile: TFoundFile);
  public
    constructor Create(const ARoot: string; const ALibrary: TArray<string>);
    destructor Destroy; override;
    function Run(const AProject: string): TUnusedFilesReport;
  end;

function KeyOf(const APath: string): string;
begin
  Result:= LowerCase(APath.Replace('/', '\'));
end;

function UnitOf(const APath: string): string;
begin
  Result:= TPath.GetFileNameWithoutExtension(APath);
end;

function IsWordChar(AChar: Char): Boolean;
begin
  Result:= AChar.IsLetterOrDigit or (AChar = '_');
end;

{ TSourceText }

constructor TSourceText.Create(const AText: string; AAsUsesList: Boolean);
begin
  inherited Create;
  FText:= AText;
  FInUses:= AAsUsesList;
  FPos:= 1;
  while FPos <= Length(FText) do
  begin
    var Ch: Char:= FText[FPos];
    if Ch = '{' then Comment('}', 1)
    else if (Ch = '(') and (Copy(FText, FPos + 1, 1) = '*') then Comment('*)', Length('(*'))
    else if (Ch = '/') and (Copy(FText, FPos + 1, 1) = '/') then Comment(#10, Length('//'))
    else if Ch = '''' then Quoted
    else if IsWordChar(Ch) then Word
    else
    begin
      if Ch = ';' then FInUses:= False;
      if FInUses then
        if Ch = '.' then FAfterDot:= True else if Ch = ',' then FAfterIn:= False;
      Inc(FPos);
    end;
  end;
  FText:= '';
end;

procedure TSourceText.Comment(const AClose: string; ASkip: Integer);
begin
  var Stop: Integer:= Pos(AClose, FText, FPos + ASkip);
  if Stop = 0 then Stop:= Length(FText) + 1;
  var Body: string:= Copy(FText, FPos + ASkip, Stop - FPos - ASkip);
  FPos:= Stop + Length(AClose);
  if Body.StartsWith('$') and (AClose <> #10) then Directive(Body.Substring(1))
  else if (Header <> '') and (Header <> WORD_UNIT) then Comments:= Comments + ' ' + Body; { asked for programs only }
end;

{ I name and INCLUDE name, not I+ and not IF. A name without an extension means .pas, a star stands for the unit's own name. }
procedure TSourceText.Directive(const ABody: string);
begin
  var Stop: Integer:= 1;
  while (Stop <= Length(ABody)) and ABody[Stop].IsLetter do Inc(Stop);
  if not MatchText(Copy(ABody, 1, Stop - 1), ['I', 'INCLUDE']) then Exit;
  if (Stop > Length(ABody)) or not ABody[Stop].IsWhiteSpace then Exit;
  var Item: TInclude;
  Item.Name:= Trim(Copy(ABody, Stop, MaxInt));
  if Item.Name.StartsWith('''') then Item.Name:= Item.Name.Substring(1).Split([''''])[0]
  else if Item.Name <> '' then Item.Name:= Item.Name.Split([' ', #9, #13, #10])[0];
  if (Item.Name = '') or Item.Name.StartsWith('%') then Exit;
  if ExtractFileExt(Item.Name) = '' then Item.Name:= Item.Name + EXT_PAS;
  Item.InUses:= FInUses;
  Includes:= Includes + [Item];
end;

procedure TSourceText.Quoted;
begin
  var Stop: Integer;
  if (Copy(FText, FPos, Length(LONG_QUOTE)) = LONG_QUOTE) and CharInSet((FText + #13)[FPos + Length(LONG_QUOTE)], [#13, #10]) then
  begin
    { a text over several lines ends at the next line that begins with three quotes }
    Stop:= FPos + Length(LONG_QUOTE);
    repeat
      Stop:= Pos(LONG_QUOTE, FText, Stop + 1);
      if Stop = 0 then Break;
      var Line: Integer:= Stop - 1;
      while (Line > 0) and CharInSet(FText[Line], [' ', #9]) do Dec(Line);
      if (Line > 0) and CharInSet(FText[Line], [#13, #10]) then Break;
    until False;
    FPos:= if Stop = 0 then Length(FText) + 1 else Stop + Length(LONG_QUOTE);
    Exit;
  end;
  Stop:= FPos + 1;
  while (Stop <= Length(FText)) and not CharInSet(FText[Stop], ['''', #13, #10]) do Inc(Stop);
  if FInUses and FAfterIn then Listed:= Listed + [Copy(FText, FPos + 1, Stop - FPos - 1)];
  FPos:= Stop + 1;
end;

procedure TSourceText.Word;
begin
  var Start: Integer:= FPos;
  while (FPos <= Length(FText)) and IsWordChar(FText[FPos]) do Inc(FPos);
  var Text: string:= Copy(FText, Start, FPos - Start);
  if Header = '' then Header:= LowerCase(Text);
  if FInUses then
  begin
    if FAfterDot and (UsedNames <> nil) then UsedNames[High(UsedNames)]:= UsedNames[High(UsedNames)] + '.' + Text
    else if SameText(Text, WORD_IN) then FAfterIn:= True
    else UsedNames:= UsedNames + [Text];
    FAfterDot:= False;
  end
  else if (Start = 1) or not CharInSet(FText[Start - 1], ['&', '.']) then
    FInUses:= SameText(Text, WORD_USES) or (SameText(Text, WORD_CONTAINS) and (Header = WORD_PACKAGE));
  if FInUses and MatchText(Text, [WORD_USES, WORD_CONTAINS]) then FAfterIn:= False;
end;

{ TProject }

constructor TProject.Create;
begin
  inherited;
  Bound:= TDictionary<string, string>.Create;
  Found:= TDictionary<string, string>.Create;
end;

destructor TProject.Destroy;
begin
  Found.Free;
  Bound.Free;
  inherited;
end;

{ TScan }

constructor TScan.Create(const ARoot: string; const ALibrary: TArray<string>);
begin
  inherited Create;
  FRoot:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(ARoot));
  FLibrary:= ALibrary;
  FPas:= TStringList.Create;
  FProjectFiles:= TStringList.Create;
  FForeign:= TStringList.Create;
  FNotRead:= TStringList.Create;
  FNotRead.Sorted:= True;
  FNotRead.Duplicates:= dupIgnore;
  FTexts:= TObjectDictionary<string, TSourceText>.Create([doOwnsValues]);
  FFolders:= TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
  FByName:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  FProjects:= TObjectList<TProject>.Create;
  FCompiled:= TObjectDictionary<string, TList<TProject>>.Create([doOwnsValues]);
  FIncluded:= TDictionary<string, string>.Create;
  FDoubt:= TDictionary<string, string>.Create;
  FOpen:= TList<TOpenName>.Create;
  FForeignNames:= TDictionary<string, string>.Create;
  FUsers:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  FIncluders:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
end;

destructor TScan.Destroy;
begin
  FIncluders.Free;
  FUsers.Free;
  FForeignNames.Free;
  FOpen.Free;
  FDoubt.Free;
  FIncluded.Free;
  FCompiled.Free;
  FProjects.Free;
  FByName.Free;
  FFolders.Free;
  FTexts.Free;
  FNotRead.Free;
  FForeign.Free;
  FProjectFiles.Free;
  FPas.Free;
  inherited;
end;

procedure AddTo(AMap: TObjectDictionary<string, TList<string>>; const AKey, AValue: string);
begin
  var List: TList<string>;
  if not AMap.TryGetValue(AKey, List) then
  begin
    List:= TList<string>.Create;
    AMap.Add(AKey, List);
  end;
  if (List.Count = 0) or (List.Last <> AValue) then List.Add(AValue);
end;

{ A folder that is a link is left out: its files belong to another place, and a link can lead back. }
procedure TScan.ReadTree(const AFolder: string);
begin
  try
    for var Path: string in TDirectory.GetFiles(AFolder) do
    begin
      var Ext: string:= LowerCase(ExtractFileExt(Path));
      if Ext = EXT_PAS then
      begin
        FPas.Add(Path);
        AddTo(FByName, LowerCase(UnitOf(Path)), Path);
      end
      else if MatchStr(Ext, [EXT_DPROJ, EXT_DPR, EXT_DPK]) then FProjectFiles.Add(Path)
      else if MatchStr(Ext, FOREIGN_PROJECTS) then FForeign.Add(Path);
    end;
    for var Path: string in TDirectory.GetDirectories(AFolder) do
    begin
      var Name: string:= ExtractFileName(Path);
      if Name.StartsWith('.') or Name.StartsWith('__') or SameText(Name, '_D-RAG') then Continue;
      if TFileAttribute.faReparsePoint in TPath.GetAttributes(Path) then Continue;
      ReadTree(Path);
    end;
  except
    on E: Exception do // a folder without the right to read: named in the report
      if (E is EInOutError) or (E is EOSError) or (E is ENotSupportedException) then FNotRead.Add(AFolder) else raise;
  end;
end;

function TScan.RawText(const APath: string): string;
begin
  try
    Result:= TSourceFile.ReadAllText(APath);
  except
    on ESourceUnreadable do
    begin
      FNotRead.Add(APath);
      Result:= '';
    end;
  end;
end;

function TScan.TextOf(const APath: string; AAsList: Boolean): TSourceText;
begin
  var Key: string:= KeyOf(APath) + IfThen(AAsList, '|');
  if FTexts.TryGetValue(Key, Result) then Exit;
  Result:= TSourceText.Create(RawText(APath), AAsList);
  FTexts.Add(Key, Result);
end;

function TScan.PasOf(const AFolder: string): TDictionary<string, string>;
begin
  var Key: string:= KeyOf(ExcludeTrailingPathDelimiter(AFolder));
  if FFolders.TryGetValue(Key, Result) then Exit;
  Result:= TDictionary<string, string>.Create;
  FFolders.Add(Key, Result);
  if TDirectory.Exists(AFolder) then
    for var Path: string in TDirectory.GetFiles(AFolder, '*' + EXT_PAS) do
      Result.AddOrSetValue(LowerCase(UnitOf(Path)), TPath.GetFullPath(Path));
end;

function TScan.InTree(const APath: string): Boolean;
begin
  Result:= KeyOf(APath).StartsWith(KeyOf(FRoot) + '\');
end;

function TScan.Short(const APath: string): string;
begin
  Result:= if InTree(APath) then APath.Substring(Length(FRoot) + 1) else APath;
end;

function MainSource(const AContent, AProjectFile: string): string;
const
  OPEN_TAG = '<mainsource>';
begin
  var Start: Integer:= Pos(OPEN_TAG, LowerCase(AContent));
  if Start > 0 then
  begin
    Inc(Start, Length(OPEN_TAG));
    Result:= TPath.Combine(ExtractFileDir(AProjectFile), Trim(Copy(AContent, Start, Pos('<', AContent, Start) - Start)));
    if TFile.Exists(Result) then Exit(TPath.GetFullPath(Result));
  end;
  for var Ext: string in [EXT_DPR, EXT_DPK] do
  begin
    Result:= ChangeFileExt(AProjectFile, Ext);
    if TFile.Exists(Result) then Exit;
  end;
  Result:= '';
end;

{ A .dpr or .dpk that a .dproj names is that project; every other one is a project of its own. }
procedure TScan.ReadProjects;
begin
  var Taken: TStringList:= TStringList.Create;
  try
    for var Pass: Boolean in [True, False] do { the .dproj files first }
      for var Path: string in FProjectFiles do
      begin
        var IsDproj: Boolean:= SameText(ExtractFileExt(Path), EXT_DPROJ);
        if (IsDproj <> Pass) or (not IsDproj and (Taken.IndexOf(Path) >= 0)) then Continue;
        var Project: TProject:= TProject.Create;
        FProjects.Add(Project);
        Project.Path:= Path;
        Project.Name:= Short(Path);
        Project.Folders:= TClosureResolver.ProjectSearchPaths(Path);
        if IsDproj then
        begin
          var Content: string:= RawText(Path);
          Project.Source:= MainSource(Content, Path);
          Project.Scopes:= DprojUnitScopes(Content);
          Project.Aliases.Aliases:= DprojUnitAliases(Content);
          Taken.Add(Project.Source);
        end
        else
        begin
          Project.Source:= Path;
          Project.Aliases:= ReadLegacyOptions(Path);
        end;
      end;
  finally
    Taken.Free;
  end;
end;

{ Every name.pas in a project file of another tool. }
procedure TScan.ReadForeign;
begin
  for var Path: string in FForeign do
  begin
    var Text: string:= LowerCase(RawText(Path));
    var Stop: Integer:= Pos(EXT_PAS, Text);
    while Stop > 0 do
    begin
      var Start: Integer:= Stop;
      while (Start > 1) and (IsWordChar(Text[Start - 1]) or (Text[Start - 1] = '.')) do Dec(Start);
      FForeignNames.TryAdd(Copy(Text, Start, Stop - Start), Short(Path));
      Stop:= Pos(EXT_PAS, Text, Stop + 1);
    end;
  end;
end;

{ Who names whom inside the tree, used files and unused ones. }
procedure TScan.ReadUsers;
begin
  var Sources: TArray<string>:= FPas.ToStringArray;
  for var Project: TProject in FProjects do
    if Project.Source <> '' then Sources:= Sources + [Project.Source];
  for var Path: string in Sources do
  begin
    var Text: TSourceText:= TextOf(Path, False);
    for var Name: string in Text.UsedNames do AddTo(FUsers, LowerCase(Name), Path);
    for var Item: TInclude in Text.Includes do
      if SameText(ExtractFileExt(Item.Name), EXT_PAS) then AddTo(FIncluders, LowerCase(UnitOf(Item.Name)), Path);
  end;
end;

function TScan.LocateUnit(AProject: TProject; const AName, AFrom: string): string;

  function InFolders(const AUnit: string): string;
  begin
    if AProject.Found.TryGetValue(AUnit, Result) then Exit;
    for var List: TArray<string> in [AProject.Folders, FLibrary] do
      for var Folder: string in List do
        if PasOf(Folder).TryGetValue(AUnit, Result) then
        begin
          AProject.Found.Add(AUnit, Result);
          Exit;
        end;
    Result:= '';
    AProject.Found.Add(AUnit, '');
  end;

begin
  var Name: string:= LowerCase(AProject.Aliases.AliasTarget(AName));
  if AProject.Bound.TryGetValue(Name, Result) then Exit;
  Result:= InFolders(Name);
  if (Result = '') and not PasOf(ExtractFileDir(AFrom)).TryGetValue(Name, Result) then Result:= '';
  if (Result <> '') or Name.Contains('.') then Exit;
  for var Scope: string in AProject.Scopes do
  begin
    Result:= InFolders(LowerCase(Scope) + '.' + Name);
    if Result <> '' then Exit;
  end;
end;

function LocateInclude(AProject: TProject; const AName, AFrom: string): string;
begin
  var Name: string:= AName.Replace('*', UnitOf(AFrom)).Replace('/', '\');
  for var Folder: string in [ExtractFileDir(AFrom)] + AProject.Folders do
  begin
    Result:= if TPath.IsPathRooted(Name) then Name else TPath.Combine(Folder, Name);
    if TFile.Exists(Result) then Exit(TPath.GetFullPath(Result));
  end;
  Result:= '';
end;

procedure TScan.NoteOpen(AProject: TProject; const AName, ABy: string);
begin
  var List: TList<string>;
  if not FByName.TryGetValue(LowerCase(AProject.Aliases.AliasTarget(AName)), List) then Exit;
  for var Path: string in List do
  begin
    var Item: TOpenName;
    Item.Path:= Path;
    Item.By:= ABy;
    Item.Project:= AProject;
    FOpen.Add(Item);
  end;
end;

procedure Bind(AProject: TProject; const APath: string; AQueue: TQueue<TStep>);
begin
  if not SameText(ExtractFileExt(APath), EXT_PAS) or not TFile.Exists(APath) then Exit;
  var Step: TStep:= Default(TStep);
  Step.Path:= TPath.GetFullPath(APath);
  Step.IsUnit:= True;
  Step.By:= AProject.Path;
  AProject.Bound.TryAdd(LowerCase(UnitOf(APath)), Step.Path);
  AQueue.Enqueue(Step);
end;

procedure TScan.Follow(AProject: TProject; const AFile: string; AText: TSourceText; AQueue: TQueue<TStep>);
begin
  for var Name: string in AText.UsedNames do
  begin
    var Step: TStep:= Default(TStep);
    Step.Path:= LocateUnit(AProject, Name, AFile);
    Step.IsUnit:= True;
    Step.By:= AFile;
    if Step.Path <> '' then AQueue.Enqueue(Step) else NoteOpen(AProject, Name, AFile);
  end;
  for var Item: TInclude in AText.Includes do
  begin
    var Step: TStep:= Default(TStep);
    Step.Path:= LocateInclude(AProject, Item.Name, AFile);
    Step.AsList:= Item.InUses;
    Step.By:= AFile;
    if Step.Path <> '' then AQueue.Enqueue(Step);
  end;
end;

{ ADoubt = '' for what the project compiles; else the reason why it is not sure, and only files nobody compiles are marked. }
procedure TScan.Walk(AProject: TProject; AQueue: TQueue<TStep>; const ADoubt: string);
begin
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    while AQueue.Count > 0 do
    begin
      var Step: TStep:= AQueue.Dequeue;
      var Key: string:= KeyOf(Step.Path);
      if not Seen.TryAdd(Key + IfThen(Step.IsUnit, '', '|'), True) then Continue;
      if ADoubt <> '' then
      begin
        { the first file gets the reason; what only that file needs says so }
        if FCompiled.ContainsKey(Key) or not FDoubt.TryAdd(Key, if Seen.Count = 1 then ADoubt else Format('used by %s, which is not clear itself', [Short(Step.By)])) then Continue;
      end
      else if Step.IsUnit then
      begin
        var List: TList<TProject>;
        if not FCompiled.TryGetValue(Key, List) then
        begin
          List:= TList<TProject>.Create;
          FCompiled.Add(Key, List);
        end;
        List.Add(AProject);
      end
      else FIncluded.TryAdd(Key, Step.By);
      { the code of Delphi itself uses nothing of the tree }
      var OfLibrary: Boolean:= False;
      if not InTree(Step.Path) then
        for var Folder: string in FLibrary do
          OfLibrary:= OfLibrary or Key.StartsWith(KeyOf(IncludeTrailingPathDelimiter(Folder)));
      if not OfLibrary then Follow(AProject, Step.Path, TextOf(Step.Path, Step.AsList), AQueue);
    end;
  finally
    Seen.Free;
  end;
end;

procedure TScan.WalkProject(AProject: TProject);
const
  REF_OPEN = '<dccreference include="';
begin
  var Queue: TQueue<TStep>:= TQueue<TStep>.Create;
  try
    if AProject.Source <> '' then
    begin
      var Text: TSourceText:= TextOf(AProject.Source, False);
      for var Item: string in Text.Listed do
        Bind(AProject, if TPath.IsPathRooted(Item) then Item else TPath.Combine(ExtractFileDir(AProject.Source), Item), Queue);
    end;
    if SameText(ExtractFileExt(AProject.Path), EXT_DPROJ) then
    begin
      var Content: string:= RawText(AProject.Path);
      var Lower: string:= LowerCase(Content);
      var Start: Integer:= Pos(REF_OPEN, Lower);
      while Start > 0 do
      begin
        Inc(Start, Length(REF_OPEN));
        var Item: string:= Copy(Content, Start, Pos('"', Content, Start) - Start).Replace('&amp;', '&');
        if not Item.Contains('$(') then
          Bind(AProject, if TPath.IsPathRooted(Item) then Item else TPath.Combine(ExtractFileDir(AProject.Path), Item), Queue);
        Start:= Pos(REF_OPEN, Lower, Start);
      end;
    end;
    if AProject.Source <> '' then Follow(AProject, AProject.Source, TextOf(AProject.Source, False), Queue);
    Walk(AProject, Queue, '');
  finally
    Queue.Free;
  end;
end;

procedure TScan.WalkOpen;
begin
  var Queue: TQueue<TStep>:= TQueue<TStep>.Create;
  try
    var I: Integer:= 0;
    while I < FOpen.Count do { a walk can add to it }
    begin
      var Item: TOpenName:= FOpen[I];
      Inc(I);
      if FCompiled.ContainsKey(KeyOf(Item.Path)) or FDoubt.ContainsKey(KeyOf(Item.Path)) then Continue;
      var Step: TStep:= Default(TStep);
      Step.Path:= Item.Path;
      Step.IsUnit:= True;
      Step.By:= Item.By;
      Queue.Enqueue(Step);
      Walk(Item.Project, Queue, Format('%s names %s, but the search path of %s does not lead to this file; the path can be set elsewhere, or hold a variable',
        [Short(Item.By), UnitOf(Item.Path), Item.Project.Name]));
    end;
  finally
    Queue.Free;
  end;
end;

function TScan.Names(AList: TList<string>): string;
begin
  var Shown: TArray<string>:= nil;
  SetLength(Shown, Min(AList.Count, NAMES_SHOWN));
  for var I: Integer:= 0 to High(Shown) do Shown[I]:= Short(AList[I]);
  Result:= string.Join(', ', Shown);
  if AList.Count > NAMES_SHOWN then Result:= Result + Format(' and %d more', [AList.Count - NAMES_SHOWN]);
end;

function TScan.ProjectNames(AList: TList<TProject>): string;
begin
  var Texts: TList<string>:= TList<string>.Create;
  try
    for var Project: TProject in AList do Texts.Add(Project.Path);
    Result:= Names(Texts);
  finally
    Texts.Free;
  end;
end;

{ Another file of the same unit name that is compiled. }
function TScan.OtherFile(const AUnit, APath: string): string;
begin
  var List: TList<string>;
  if FByName.TryGetValue(LowerCase(AUnit), List) then
    for var Path: string in List do
      if not SameText(Path, APath) and FCompiled.ContainsKey(KeyOf(Path)) then Exit(Path);
  for var Project: TProject in FProjects do
    if (Project.Bound.TryGetValue(LowerCase(AUnit), Result) or Project.Found.TryGetValue(LowerCase(AUnit), Result))
      and (Result <> '') and not SameText(Result, APath) then Exit;
  Result:= '';
end;

{ A used file names the unit and gets another file for it, one of Delphi itself perhaps: which one? }
function TScan.MeantByUsers(const AFile: TFoundFile; AUsers: TList<string>): string;
begin
  for var User: string in AUsers do
  begin
    var Project: TProject:= nil;
    var List: TList<TProject>;
    if FCompiled.TryGetValue(KeyOf(User), List) then Project:= List[0]
    else
      for var Item: TProject in FProjects do
        if SameText(Item.Source, User) then Project:= Item;
    if Project = nil then Continue;
    Result:= LocateUnit(Project, AFile.UnitName, User);
    if (Result <> '') and not SameText(Result, AFile.Path) then Exit;
  end;
  Result:= '';
end;

{ Only what looks like an entry of a uses list: the name, then a comma, a semicolon or "in". A word of a sentence is none. }
function TScan.InComment(const AUnit: string): string;

  function IsEntry(const AText: string; AAt: Integer): Boolean;
  begin
    if (AAt > 1) and (IsWordChar(AText[AAt - 1]) or (AText[AAt - 1] = '.')) then Exit(False);
    var Rest: string:= Copy(AText, AAt + Length(AUnit), MaxInt).TrimLeft;
    Result:= Rest.StartsWith(',') or Rest.StartsWith(';') or Rest.StartsWith('in ''');
  end;

begin
  for var Project: TProject in FProjects do
    if Project.Source <> '' then
    begin
      var Text: string:= LowerCase(TextOf(Project.Source, False).Comments);
      var At: Integer:= Pos(LowerCase(AUnit), Text);
      while At > 0 do
      begin
        if IsEntry(Text, At) then Exit(Short(Project.Source));
        At:= Pos(LowerCase(AUnit), Text, At + 1);
      end;
    end;
  Result:= '';
end;

{ The most telling reason first. }
procedure TScan.JudgeUnused(var AFile: TFoundFile);
begin
  var Name: string:= LowerCase(AFile.UnitName);
  var List: TList<string>;
  AFile.Fate:= ffUnused;
  var Other: string:= OtherFile(AFile.UnitName, AFile.Path);
  if (Other = '') and FUsers.TryGetValue(Name, List) then Other:= MeantByUsers(AFile, List);
  if Other <> '' then
  begin
    AFile.Reason:= 'copy';
    AFile.Detail:= 'the projects compile another file of this name: ' + Short(Other);
    Exit;
  end;
  Other:= InComment(AFile.UnitName);
  if Other <> '' then
  begin
    AFile.Reason:= 'commented-out';
    AFile.Detail:= 'named only in a comment of ' + Other;
    Exit;
  end;
  if FUsers.TryGetValue(Name, List) and ((List.Count > 1) or not SameText(List[0], AFile.Path)) then
  begin
    AFile.Reason:= 'only-by-unused';
    AFile.Detail:= 'used only by files that are unused themselves: ' + Names(List);
    Exit;
  end;
  if FIncluders.TryGetValue(Name, List) then
  begin
    AFile.Reason:= 'only-by-unused';
    AFile.Detail:= 'included only by files that are unused themselves: ' + Names(List);
    Exit;
  end;
  AFile.Reason:= 'nobody';
  AFile.Detail:= 'no program, package or unit names it';
  var Header: string:= TextOf(AFile.Path, False).Header;
  if Header <> WORD_UNIT then
    AFile.Detail:= AFile.Detail + IfThen(Header = '', '; the file is empty', '; it does not begin with "unit"');
end;

procedure TScan.Judge(var AFile: TFoundFile; AWanted: TProject);
begin
  var Key: string:= KeyOf(AFile.Path);
  var List: TList<TProject>;
  if FCompiled.TryGetValue(Key, List) then
  begin
    if (AWanted = nil) or List.Contains(AWanted) then Exit;
    AFile.Fate:= ffOtherProjects;
    AFile.Reason:= 'other-project';
    AFile.Detail:= 'compiled by ' + ProjectNames(List);
    Exit;
  end;
  var By: string;
  if FIncluded.TryGetValue(Key, By) then
  begin
    AFile.Fate:= ffIncluded;
    AFile.Reason:= 'include';
    AFile.Detail:= 'included by ' + Short(By);
    Exit;
  end;
  if FDoubt.TryGetValue(Key, By) then
  begin
    AFile.Fate:= ffUnclear;
    AFile.Reason:= 'path-unknown';
    AFile.Detail:= By;
  end
  else if FForeignNames.TryGetValue(LowerCase(AFile.UnitName), By) then
  begin
    AFile.Fate:= ffUnclear;
    AFile.Reason:= 'other-tool';
    AFile.Detail:= By + ' names it; project files of C++Builder and Lazarus are not followed';
  end
  else if MatchStr(TextOf(AFile.Path, False).Header, [WORD_PROGRAM, WORD_LIBRARY]) then
  begin
    AFile.Fate:= ffUnclear;
    AFile.Reason:= 'program-in-pas';
    AFile.Detail:= 'it is a program itself, written in a .pas file';
  end
  else JudgeUnused(AFile);
end;

function TScan.Run(const AProject: string): TUnusedFilesReport;
begin
  ReadTree(FRoot);
  if (AProject <> '') and (FProjectFiles.IndexOf(TPath.GetFullPath(AProject)) < 0) then FProjectFiles.Add(TPath.GetFullPath(AProject));
  FPas.Sort;
  FProjectFiles.Sort;
  ReadProjects;
  ReadForeign;
  for var Project: TProject in FProjects do WalkProject(Project);
  WalkOpen;
  ReadUsers;
  var Wanted: TProject:= nil;
  Result:= Default(TUnusedFilesReport);
  Result.Folder:= FRoot;
  for var Project: TProject in FProjects do
  begin
    Result.Projects:= Result.Projects + [Project.Path];
    if (AProject <> '') and (SameText(Project.Path, TPath.GetFullPath(AProject)) or SameText(Project.Source, TPath.GetFullPath(AProject))) then
      Wanted:= Project;
  end;
  if Wanted <> nil then Result.Project:= Wanted.Path;
  for var Path: string in FPas do
  begin
    var Item: TFoundFile:= Default(TFoundFile);
    Item.Path:= Path;
    Item.UnitName:= UnitOf(Path);
    Judge(Item, Wanted);
    Result.Files:= Result.Files + [Item];
  end;
  Result.NotRead:= FNotRead.ToStringArray;
end;

{ TUnusedFilesReport }

function TUnusedFilesReport.Those(AFate: TFileFate): TArray<TFoundFile>;
begin
  Result:= nil;
  for var Item: TFoundFile in Files do
    if Item.Fate = AFate then Result:= Result + [Item];
end;

function FindUnusedFiles(const AFolder, AProject: string; const ALibraryFolders: TArray<string>): TUnusedFilesReport;
begin
  var Scan: TScan:= TScan.Create(AFolder, ALibraryFolders);
  try
    Result:= Scan.Run(AProject);
  finally
    Scan.Free;
  end;
end;

procedure AddUsersOfIndex(var AReport: TUnusedFilesReport; const AIndex: string; const AUsers: TUsersOfFile);
begin
  var Root: string:= KeyOf(AReport.Folder) + '\';
  var Moved: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Again: Boolean:= True;
    while Again do { a file that only a moved file uses moves too }
    begin
      Again:= False;
      for var I: Integer:= 0 to High(AReport.Files) do
      begin
        if AReport.Files[I].Fate in [ffUsed, ffOtherProjects] then Continue;
        for var User: string in AUsers(AReport.Files[I]) do
        begin
          var Key: string:= KeyOf(User);
          if Key.StartsWith(Root) and not Moved.ContainsKey(Key) then Continue;
          AReport.Files[I].Fate:= ffOtherProjects;
          AReport.Files[I].Reason:= 'index';
          AReport.Files[I].Detail:= Format('the index %s has it: used by %s', [AIndex, User]);
          Moved.AddOrSetValue(KeyOf(AReport.Files[I].Path), True);
          Again:= True;
          Break;
        end;
      end;
    end;
  finally
    Moved.Free;
  end;
end;

end.
