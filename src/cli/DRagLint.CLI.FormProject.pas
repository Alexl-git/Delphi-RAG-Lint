unit DRagLint.CLI.FormProject;

{ drag-lint 2.11, lane STYLE311: what the commands that change forms ask first - which index, which library, which files are ours. Taken
  out of DRagLint.CLI.FormRealign, so that form-realign and form-colours answer the same. }

interface

uses
  System.SysUtils,
  DRagLint.V151.Api;

type
  /// <summary>The project of a run, as the command line names it.</summary>
  TFormProject = record
  strict private
    function OpenLibrary: Boolean;
  public
    /// <summary>The value of --db; '' = not given.</summary>
    Db: string;
    /// <summary>The value of --project; '' = not given.</summary>
    Project: string;
    /// <summary>The value of --library-db; '' = the one of the settings, none = no library.</summary>
    LibraryDb: string;
    /// <summary>Does the command know the controls that come with Delphi without a library? It changes what is said when none is there.</summary>
    KnowsStandard: Boolean;
    /// <summary>The index, filled by Locate.</summary>
    DbPath: string;
    /// <summary>The project for the planners, filled by Open.</summary>
    Ctx: TV151ProjectCtx;
    /// <summary>What the reports name: the project file, else the index.</summary>
    /// <returns>A full path.</returns>
    function Source: string;
    /// <summary>Finds the index.</summary>
    /// <returns>'' when it is there, else what is wrong.</returns>
    function Locate: string;
    /// <summary>Opens the index read-only and the library. Without a library a warning goes to stderr.</summary>
    /// <returns>False when the index cannot be opened; the reason is on stderr.</returns>
    function Open: Boolean;
    /// <summary>Tells own files from those of a library the project uses.</summary>
    /// <returns>True for a file under a root of the project.</returns>
    /// <exception cref="EArgumentException">The configuration of the roots is damaged.</exception>
    function OwnFiles: TPredicate<string>;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.StrUtils,
  DRagLint.CLI.Common,
  DRagLint.CLI.Support,
  DRagLint.Index.Manifest,
  DRagLint.Project.OwnRoots;

const
  NO_LIBRARY = 'none';

function TFormProject.Source: string;
begin
  Result:= if Project <> '' then ExpandFileName(Project) else DbPath;
end;

function TFormProject.Locate: string;
begin
  Result:= '';
  if (Db <> '') = (Project <> '') then
    Exit('give --project <x.dproj> or --db <file.sqlite>, one of them');
  if Db <> '' then
    DbPath:= ExpandFileName(Db)
  else
  begin
    var ProjectFile:= ExpandFileName(Project);
    if not TFile.Exists(ProjectFile) then
      Exit('project file not found: ' + ProjectFile);
    var Manifest: TIndexManifest;
    try
      Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    except
      on E: Exception do
        Manifest:= Default(TIndexManifest); { no manifest: the _D-RAG folder of the project }
    end;
    var Claimants: TArray<string>;
    if ResolveOwnProjectDb(Manifest, ProjectFile, DbPath, Claimants) = pdmAmbiguous then
      Exit(Format('%d indexes hold %s; name one with --db: %s', [Length(Claimants), ProjectFile, string.Join('; ', Claimants)]));
  end;
  if not TFile.Exists(DbPath) then
    Result:= Format('no index: %s. Build it with `drag-lint index --project <X.dproj>`', [DbPath]);
end;

{ Without the library the class of a control is often not known. }
function TFormProject.OpenLibrary: Boolean;
begin
  if SameText(LibraryDb, NO_LIBRARY) then
    Exit(True);
  { the project and its index tell which Delphi it is for, and so which library fits }
  var Args:= Default(TArgs);
  Args.ProjectPath:= Project;
  Args.DbPaths:= [DbPath];
  var Path:= if LibraryDb <> '' then ExpandFileName(LibraryDb) else ResolveLibraryDb(Args);
  var Why:= '';
  if Path <> '' then
    Ctx.LibStore:= OpenLibraryStoreIfCurrent(Path, Why);
  Result:= Ctx.LibStore <> nil;
  if not Result and KnowsStandard then
    Writeln(ErrOutput, 'drag-lint: note: no library index for this run: the controls that come with Delphi are known, those of other libraries are not. ', Why)
  else if not Result then
    Writeln(ErrOutput, 'drag-lint: warning: no library index for this run, so many control classes are not known and their forms are not changed. ' +
      'Name one with --library-db. ', Why);
end;

function TFormProject.Open: Boolean;
begin
  Ctx:= Default(TV151ProjectCtx);
  Ctx.Store:= OpenReadOnlyStore(DbPath, Result);
  if not Result then
    Exit;
  OpenLibrary;
  var Paths:= TList<string>.Create;
  try
    for var FileId in Ctx.Store.GetAllFileIds do
    begin
      var Path:= Ctx.Store.GetFilePath(FileId);
      { a .dpr says whether the program has a VCL style }
      if MatchText(ExtractFileExt(Path), ['.pas', '.dpr']) and TFile.Exists(Path) then
        Paths.Add(Path);
    end;
    Ctx.FilePaths:= Paths.ToArray;
    if Project <> '' then
      Ctx.ProjectPath:= Source;
  finally
    Paths.Free;
  end;
end;

function TFormProject.OwnFiles: TPredicate<string>;
begin
  var Own:= TOwnRoots.Load(if Project <> '' then ExtractFilePath(Source) else AnchorDirForDb(DbPath));
  if Own.Error <> '' then
    raise EArgumentException.Create(Own.Error);
  Result:= function(pPath: string): Boolean
    begin
      Result:= Own.IsOurs(pPath);
    end;
end;

end.
