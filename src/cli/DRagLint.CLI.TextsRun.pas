unit DRagLint.CLI.TextsRun;

{ drag-lint 2.18, translation helper (lane TRANSSTEP2): what export-texts, import-texts and check-texts have in common: they read the texts of
  one program, and know where its translations are kept. }

interface

uses
  System.Generics.Collections,
  DRagLint.Report.Texts,
  DRagLint.Report.TextsMatch,
  DRagLint.Report.TextsSecret,
  DRagLint.Report.TextsStore;

type
  /// <summary>The program whose texts are asked for.</summary>
  TTextProgram = record
    /// <summary>The project file; '' = a folder.</summary>
    Project: string;
    /// <summary>The folder instead of a project.</summary>
    Root: string;
    /// <summary>The field repository; '' = none.</summary>
    Repo: string;
    /// <summary>The language of the translations; '' = none asked for.</summary>
    Language: string;
  end;

  /// <summary>Its texts of today, and the kept translations beside them.</summary>
  TTextRun = class
  private
    FAsked: TTextProgram;
    FInput: TTextInput;
    FTexts: TTextList;
    FKept: ITranslationStore;
    FKnown: TArray<TTranslation>;
    FMatches: TTextMatches;
    FSecrets: TTextSecrets;
    function Scope: TTextScope;
  public
    /// <summary>Finds the files. Nothing is read yet.</summary>
    /// <param name="pAsked">The program; its files exist.</param>
    constructor Create(const pAsked: TTextProgram);
    /// <summary>Frees the texts.</summary>
    destructor Destroy; override;
    /// <summary>Is this a file the run reads, so that no answer may be written over it?</summary>
    /// <param name="pPath">A full path.</param>
    /// <returns>True = a source, the project, the repository or the translations.</returns>
    function Owns(const pPath: string): Boolean;
    /// <summary>Reads the kept translations and all texts, and compares them.</summary>
    /// <param name="pOnlyForms">Not the code and the repository, which takes long: their translations then count as gone.</param>
    /// <exception cref="ETranslationStore">The translations are damaged.</exception>
    procedure Read(pOnlyForms: Boolean = False);
    /// <summary>The texts of today.</summary>
    property Texts: TTextList read FTexts;
    /// <summary>Paths are shown relative to it.</summary>
    property BaseDir: string read FInput.BaseDir;
    /// <summary>Where the translations are; nil without a language.</summary>
    property Kept: ITranslationStore read FKept;
    /// <summary>The kept translations.</summary>
    property Known: TArray<TTranslation> read FKnown;
    /// <summary>Both compared.</summary>
    property Matches: TTextMatches read FMatches;
    /// <summary>Masks passwords: the file of the translations can have been changed by hand.</summary>
    property Secrets: TTextSecrets read FSecrets;
  end;

/// <summary>Why these arguments name no program.</summary>
/// <param name="pAsked">The arguments.</param>
/// <returns>'' = they do.</returns>
function ProgramProblem(const pAsked: TTextProgram): string;

/// <summary>Writes a table for a spreadsheet: UTF-8 with its mark, because Excel knows UTF-8 by it.</summary>
/// <param name="pFile">The full path; its folder is made.</param>
/// <param name="pTable">The table.</param>
procedure WriteSheet(const pFile, pTable: string);

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DRagLint.CLI.FontReport, // dl:unit DRagLint.CLI.FontReport accepted -- the files of a project or folder are found the same way
  DRagLint.CLI.LintRun, // dl:unit DRagLint.CLI.LintRun accepted -- the defines of a project are found the way lint finds them
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  DRagLint.Core.NameRegEx,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- the translations lie in the folder of the repository
  DRagLint.Report.TextsCode,
  DRagLint.Report.TextsForm,
  DRagLint.Report.TextsRepo;

const
  PROJECT_EXTENSIONS: array[0..2] of string = ('.dproj', '.dpr', '.dpk');
  LANGUAGE_EXTENSION = '.po';

{ Each file once: the closure of a project can name one twice. }
function OneEach(const pFiles: TArray<string>): TArray<string>;
begin
  var Seen:= TDictionary<string, Boolean>.Create;
  var Files:= TList<string>.Create;
  try
    for var Path in pFiles do
      if Seen.TryAdd(LowerCase(Path), True) then
        Files.Add(Path);
    Result:= Files.ToArray;
  finally
    Files.Free;
    Seen.Free;
  end;
end;

{ The FireMonkey forms of the units: uMain.fmx, and uMain.iPhone.fmx for one device. }
function FireMonkeyForms(const pFiles: TArray<string>): TArray<string>;
const
  EXTENSION = '.fmx';
begin
  Result:= nil;
  var Units:= TDictionary<string, Boolean>.Create;
  var Folders:= TDictionary<string, Boolean>.Create;
  try
    for var Path in pFiles do
      if SameText(ExtractFileExt(Path), '.pas') then
      begin
        Units.AddOrSetValue(LowerCase(ChangeFileExt(Path, '')), True);
        Folders.AddOrSetValue(LowerCase(ExtractFileDir(Path)), True);
      end;
    for var Folder in Folders.Keys do
      if DirectoryExists(Folder) then
        for var Form in TDirectory.GetFiles(Folder, '*' + EXTENSION) do
        begin
          var Name:= LowerCase(ChangeFileExt(Form, ''));
          if Units.ContainsKey(Name) or Units.ContainsKey(ChangeFileExt(Name, '')) then
            Result:= Result + [Form];
        end;
  finally
    Folders.Free;
    Units.Free;
  end;
  TArray.Sort<string>(Result);
end;

function ProgramProblem(const pAsked: TTextProgram): string;
begin
  Result:= '';
  if (pAsked.Project = '') = (pAsked.Root = '') then
    Result:= 'give --project <project file> or --root <folder>, one of them'
  else if (pAsked.Project <> '') and not MatchText(ExtractFileExt(pAsked.Project), PROJECT_EXTENSIONS) then
    Result:= '--project takes a .dproj, .dpr or .dpk: ' + pAsked.Project
  else if (pAsked.Project <> '') and not FileExists(pAsked.Project) then
    Result:= 'project file not found: ' + pAsked.Project
  else if (pAsked.Root <> '') and not DirectoryExists(pAsked.Root) then
    Result:= 'folder not found: ' + pAsked.Root
  else if (pAsked.Repo <> '') and not FileExists(pAsked.Repo) then
    Result:= 'repository not found: ' + pAsked.Repo
  else if (pAsked.Language <> '') and (pAsked.Project = '') then
    Result:= '--language needs --project: the translations are kept beside it'
  else if (pAsked.Language <> '') and not TRegEx.IsMatch(pAsked.Language, '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$') then
    Result:= '--language takes a code like de or pt-BR: ' + pAsked.Language;
end;

procedure WriteSheet(const pFile, pTable: string);
begin
  CreateFolderOf(pFile);
  TFile.WriteAllBytes(pFile, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(pTable));
end;

{ ---------- TTextRun ---------- }

constructor TTextRun.Create(const pAsked: TTextProgram);
begin
  inherited Create;
  FAsked:= pAsked;
  FTexts:= TTextList.Create;
  FSecrets:= TTextSecrets.Create;
  FInput:= Default(TTextInput);
  FInput.Project:= pAsked.Project;
  FInput.BaseDir:= if pAsked.Project <> '' then ExtractFileDir(pAsked.Project) else pAsked.Root;
  FInput.RepoFile:= pAsked.Repo;
  var Files:= OneEach(FontSourceFiles(pAsked.Project, pAsked.Root));
  FInput.Files:= Files + FireMonkeyForms(Files);
  if pAsked.Language <> '' then
    FKept:= TextFileStore(TPath.Combine(TPath.Combine(FInput.BaseDir, REPO_FOLDER_NAME),
      Format('%s.%s%s', [TPath.GetFileNameWithoutExtension(pAsked.Project), pAsked.Language, LANGUAGE_EXTENSION])), pAsked.Language);
end;

destructor TTextRun.Destroy;
begin
  FSecrets.Free;
  FTexts.Free;
  inherited;
end;

function TTextRun.Owns(const pPath: string): Boolean;
begin
  Result:= MatchText(pPath, FInput.Files + [FAsked.Project, FAsked.Repo]) or Assigned(FKept) and SameText(pPath, FKept.Where);
end;

{ A form with a list nobody can read is among the unread ones: better not seen than gone. }
function TTextRun.Scope: TTextScope;
begin
  Result:= Default(TTextScope);
  Result.HasRepo:= FAsked.Repo <> '';
  for var Path in FInput.Files do
    if TSourceFile.WasUnreadable(Path) then
      Result.UnreadUnits:= Result.UnreadUnits + [TPath.GetFileNameWithoutExtension(Path)];
end;

procedure TTextRun.Read(pOnlyForms: Boolean);
begin
  if Assigned(FKept) then
    FKnown:= FKept.Load;
  FormTextSource.Collect(FInput, FTexts);
  if not pOnlyForms then
  begin
    { a text in a branch this build does not compile is not shown }
    TAstParseCache.SetPreprocess(True, ResolveIndexProfile(FAsked.Project, '', ''));
    for var Source in [CodeTextSource, RepoTextSource] do
      Source.Collect(FInput, FTexts);
  end;
  if Assigned(FKept) then
    FMatches:= MatchTexts(FTexts.Items.ToArray, FKnown, Scope);
end;

end.
