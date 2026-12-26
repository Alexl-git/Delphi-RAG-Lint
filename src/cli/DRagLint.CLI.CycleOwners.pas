unit DRagLint.CLI.CycleOwners;

{ 2.9 W3-6: which OTHER projects compile a unit that `cycles --fix` changes. The fix registers the unit it creates in the
  project it was given; a second program that lists the same source files then does not compile until the new unit is
  listed there too. }

interface

uses
  System.JSON;

type
  /// <summary>A project besides the fixed one that lists or compiles a changed unit.</summary>
  TOtherProject = record
    /// <summary>Full path of its .dproj, .dpr or .dpk.</summary>
    ProjectFile: string;
    /// <summary>The changed units it holds, without path and extension.</summary>
    Units: TArray<string>;
  end;

/// <summary>Finds the other projects that hold one of the changed files.</summary>
/// <param name="pFiles">Full paths of the files the fix changes; only .pas files are asked about.</param>
/// <param name="pProject">The project the fix registers its new units in; never part of the answer.</param>
/// <param name="pDb">The index of that project.</param>
/// <param name="pPlatform">--platform; '' = every platform.</param>
/// <returns>Each project once, in the order found. Two sources: the indexes the manifest configures, and every .dpr and
/// .dpk of the repository the project lives in (the nearest folder with .git or .hg; without one, the project folder).</returns>
/// <remarks>Reads only. A project that finds the unit by its search path alone and has no index is not found. A manifest
/// that cannot be read leaves the second source.</remarks>
function OtherProjectsOf(const pFiles: TArray<string>; const pProject, pDb, pPlatform: string): TArray<TOtherProject>;

/// <summary>The text lines for a report.</summary>
/// <param name="pProjects">As OtherProjectsOf returned them.</param>
/// <param name="pNewUnits">The units the fix creates.</param>
/// <returns>A heading and one line per project; empty when there is no other project or no new unit.</returns>
function OtherProjectLines(const pProjects: TArray<TOtherProject>; const pNewUnits: TArray<string>): TArray<string>;

/// <summary>The same as a JSON array of {project, units[]}.</summary>
/// <param name="pProjects">As OtherProjectsOf returned them.</param>
/// <returns>A new array, owned by the caller.</returns>
function OtherProjectsJson(const pProjects: TArray<TOtherProject>): TJSONArray;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  DRagLint.Index.Manifest,
  DRagLint.Refactor.MultiProjectRename;

const
  REPO_MARKS: array[0..1] of string = ('.git', '.hg');
  LISTED_UNIT = '''([^'']+\.pas)''';

{ One program under two names: App.dpr and App.dproj. }
function SameProject(const pLeft, pRight: string): Boolean;
begin
  Result:= SameText(ChangeFileExt(pLeft, ''), ChangeFileExt(pRight, ''));
end;

procedure AddUnit(var pList: TArray<TOtherProject>; const pProject, pUnit: string);
begin
  for var I: Integer:= 0 to High(pList) do
    if SameProject(pList[I].ProjectFile, pProject) then
    begin
      if not MatchText(pUnit, pList[I].Units) then pList[I].Units:= pList[I].Units + [pUnit];
      Exit;
    end;
  var One: TOtherProject;
  One.ProjectFile:= pProject;
  One.Units:= [pUnit];
  pList:= pList + [One];
end;

function RepositoryOf(const pFolder: string): string;
begin
  var Folder: string:= ExcludeTrailingPathDelimiter(pFolder);
  while Folder <> '' do
  begin
    for var Mark: string in REPO_MARKS do
    begin
      var At: string:= TPath.Combine(Folder, Mark);
      if TDirectory.Exists(At) or TFile.Exists(At) then Exit(Folder); { a worktree has a .git FILE }
    end;
    Folder:= ParentDirOrEmpty(Folder);
  end;
  Result:= ExcludeTrailingPathDelimiter(pFolder);
end;

{ Every .dpr and .dpk below pFolder; folders whose name starts with a dot are left out, an unreadable one is skipped. }
procedure CollectPrograms(const pFolder: string; var pPrograms: TArray<string>);
var
  Entry: TSearchRec;
begin
  {$WARN SYMBOL_PLATFORM OFF} { faSymLink: the engine is a Windows program }
  if FindFirst(TPath.Combine(pFolder, '*'), faAnyFile, Entry) <> 0 then Exit;
  try
    repeat
      if StartsStr('.', Entry.Name) then Continue;
      var Path: string:= TPath.Combine(pFolder, Entry.Name);
      if (Entry.Attr and faDirectory) <> 0 then
      begin
        if (Entry.Attr and faSymLink) = 0 then CollectPrograms(Path, pPrograms);
      end
      else if MatchText(ExtractFileExt(Entry.Name), ['.dpr', '.dpk']) then pPrograms:= pPrograms + [Path];
    until FindNext(Entry) <> 0;
  finally
    FindClose(Entry);
  end;
  {$WARN SYMBOL_PLATFORM DEFAULT}
end;

{ The units of pFiles that the program or package pProgram names with a path. }
procedure AddListed(const pProgram: string; const pFiles: TArray<string>; var pList: TArray<TOtherProject>);
var
  Text: string;
begin
  try
    Text:= TSourceFile.ReadAllText(pProgram);
  except  // dl:ok try-except-swallowed@065c -- a program held by another process cannot be asked; the fix itself does not need the answer
    on EInOutError do Exit; { held by another program: it cannot be asked, and the fix itself does not need it }
  end;
  for var Hit: TMatch in TRegEx.Matches(Text, LISTED_UNIT, [roIgnoreCase]) do
  begin
    var Path: string:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(pProgram), Hit.Groups[1].Value));
    if MatchText(Path, pFiles) then AddUnit(pList, pProgram, ChangeFileExt(ExtractFileName(Path), ''));
  end;
end;

function OtherProjectsOf(const pFiles: TArray<string>; const pProject, pDb, pPlatform: string): TArray<TOtherProject>;
var
  Sources : TArray<string>;
  Programs: TArray<string>;
begin
  Result:= nil;
  Sources:= nil;
  for var F: string in pFiles do
    if SameText(ExtractFileExt(F), '.pas') then Sources:= Sources + [ExpandFileName(F)];
  if Sources = nil then Exit;
  var Own: string:= ExpandFileName(pProject);
  try
    var Manifest: TIndexManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    for var F: string in Sources do
    begin
      var Found: TOwnerDiscovery:= FindRenameOwners(Manifest, pPlatform, F, pDb);
      for var Owner: TRenameOwner in Found.Owners do
        if (Owner.ProjectFile <> '') and not SameProject(Owner.ProjectFile, Own) then
          AddUnit(Result, Owner.ProjectFile, ChangeFileExt(ExtractFileName(F), ''));
      for var Project: string in Found.UnindexedProjects do
        if not SameProject(Project, Own) then AddUnit(Result, Project, ChangeFileExt(ExtractFileName(F), ''));
    end;
  except
    on E: Exception do
      Writeln(ErrOutput, Format('drag-lint: note: cycles --fix: the configured indexes were not asked for other projects (%s: %s)', [E.ClassName, E.Message]));
  end;
  Programs:= nil;
  CollectPrograms(RepositoryOf(ExtractFilePath(Own)), Programs);
  for var P: string in Programs do
    if not SameProject(P, Own) then AddListed(P, Sources, Result);
end;

function OtherProjectLines(const pProjects: TArray<TOtherProject>; const pNewUnits: TArray<string>): TArray<string>;
begin
  Result:= nil;
  if (pProjects = nil) or (pNewUnits = nil) then Exit;
  Result:= [Format('Other projects use a unit this fix changes. Add %s to them too, or they do not compile:', [string.Join(', ', pNewUnits)])];
  for var P: TOtherProject in pProjects do
    Result:= Result + [Format('  %s (%s)', [P.ProjectFile, string.Join(', ', P.Units)])];
end;

function OtherProjectsJson(const pProjects: TArray<TOtherProject>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var P: TOtherProject in pProjects do
  begin
    var Units: TJSONArray:= TJSONArray.Create;
    for var U: string in P.Units do Units.Add(U);
    Result.AddElement(TJSONObject.Create.AddPair('project', P.ProjectFile).AddPair('units', Units));
  end;
end;

end.
