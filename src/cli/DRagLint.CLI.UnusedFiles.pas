unit DRagLint.CLI.UnusedFiles;

{ 2.13 -- `drag-lint reconcile-project <folder|project> --unused-files`: the .pas files that no project of a folder compiles. }

interface

uses
  DRagLint.CLI.Common;

/// <summary>Prints the .pas files of a folder tree that no program, library or package compiles, each with the reason; files
/// that only an include directive takes in, files of other projects and unclear ones stand apart.</summary>
/// <param name="AArgs">Path = a folder, or a project whose folder is meant; ProjectPath names the project when Path is a
/// folder; DbPaths = indexes of projects outside the folder; AsJson, CheckPlatform.</param>
/// <returns>0 with the report; 2 for a usage error, a folder without a project, or an index that cannot be read.</returns>
/// <remarks>Read only: --apply is refused, and an index is opened without write access.</remarks>
function DoUnusedFiles(const AArgs: TArgs): Integer;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Core.JsonFile,
  DRagLint.Core.Model,
  DRagLint.CLI.Support,
  DRagLint.Project.Resolver,
  DRagLint.Project.TargetStudio,
  DRagLint.Project.UnusedFiles;

const
  EXIT_OK = 0;
  EXIT_USAGE = 2;
  SCHEMA = 'unused-files/1';
  USAGE = 'Usage: drag-lint reconcile-project <folder|App.dproj> --unused-files [--project <App.dproj>] [--db <index of another project>] [--json]';
  ONLY_REPORT = 'reconcile-project --unused-files only reports; it never deletes or changes a file. Leave out --apply.';
  NO_PROJECT = 'no .dproj, .dpr or .dpk below %s: without a project every file would count as unused';
  FATES: array[ffUnused..ffUnclear] of string = ('unused', 'only_included', 'other_projects', 'not_clear');
  HEADS: array[ffUnused..ffUnclear] of string = (
    'UNUSED (%d) - no program, library or package below this folder compiles them:',
    'ONLY INCLUDED (%d) - no unit of a project; an include directive takes them in:',
    'USED BY OTHER PROJECTS (%d) - look there before you change or remove them:',
    'NOT CLEAR (%d) - a project names them, and it is not known whether this file is meant:');
  LIMITS = 'Nothing was changed. All conditional branches count as used. A project outside this folder is not seen: give its index with --db.';

function RelativeTo(const AFolder, APath: string): string;
begin
  var Root: string:= IncludeTrailingPathDelimiter(AFolder);
  Result:= if StartsText(Root, APath) then APath.Substring(Length(Root)) else APath;
end;

function ReportJson(const AReport: TUnusedFilesReport): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('schema', SCHEMA);
  Result.AddPair('folder', AReport.Folder);
  Result.AddPair('project', AReport.Project);
  Result.AddPair('pas_files', TJSONNumber.Create(Length(AReport.Files)));
  var Projects: TJSONArray:= TJSONArray.Create;
  for var Path: string in AReport.Projects do Projects.Add(Path);
  Result.AddPair('projects', Projects);
  for var Fate: TFileFate:= Low(FATES) to High(FATES) do
  begin
    var Rows: TJSONArray:= TJSONArray.Create;
    for var Item: TFoundFile in AReport.Those(Fate) do
    begin
      var Row: TJSONObject:= TJSONObject.Create;
      Row.AddPair('file', Item.Path);
      Row.AddPair('relPath', RelativeTo(AReport.Folder, Item.Path));
      Row.AddPair('unit', Item.UnitName);
      Row.AddPair('reason', Item.Reason);
      Row.AddPair('detail', Item.Detail);
      Rows.AddElement(Row);
    end;
    Result.AddPair(FATES[Fate], Rows);
  end;
  var NotRead: TJSONArray:= TJSONArray.Create;
  for var Path: string in AReport.NotRead do NotRead.Add(Path);
  Result.AddPair('not_read', NotRead);
end;

procedure WriteReport(const AReport: TUnusedFilesReport);
begin
  Writeln(Format('%s: %d .pas file(s), %d project(s) (.dproj, or a .dpr / .dpk without one)', [AReport.Folder, Length(AReport.Files), Length(AReport.Projects)]));
  if AReport.Project <> '' then Writeln('asked for: ' + RelativeTo(AReport.Folder, AReport.Project));
  for var Fate: TFileFate:= Low(FATES) to High(FATES) do
  begin
    var Items: TArray<TFoundFile>:= AReport.Those(Fate);
    if (Items = nil) and (Fate <> ffUnused) then Continue;
    Writeln(Format(HEADS[Fate], [Length(Items)]));
    for var Item: TFoundFile in Items do Writeln(Format('  %s  [%s] %s', [RelativeTo(AReport.Folder, Item.Path), Item.Reason, Item.Detail]));
  end;
  if AReport.NotRead <> nil then
  begin
    Writeln(Format('NOT READ (%d) - what they use is not known:', [Length(AReport.NotRead)]));
    for var Path: string in AReport.NotRead do Writeln('  ' + RelativeTo(AReport.Folder, Path));
  end;
  Writeln(LIMITS);
end;

{ The library path of the Delphi that the project is for; for a folder that of the default Delphi. }
function LibraryFolders(const AArgs: TArgs; const AProject: string): TArray<string>;
begin
  var Resolver: TProjectResolver:= ResolveTargetStudio(AProject).OpenResolver;
  try
    Result:= Resolver.ReadPlatformLibraryPaths(EffectiveIndexPlatform(AArgs.CheckPlatform, AProject));
  finally
    Resolver.Free;
  end;
end;

{ What the index at ADb says. A file that the index does not have can be another one of the same name, so it gets no answer. }
function AddIndex(var AReport: TUnusedFilesReport; const ADb: string): Boolean;
begin
  if not TFile.Exists(ADb) then
  begin
    Writeln(ErrOutput, 'ERROR: index not found: ', ADb);
    Exit(False);
  end;
  var Store: ISymbolStore:= OpenReadOnlyStore(ADb, Result);
  if not Result then Exit;
  var Known: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Stamp: TFileStamp in Store.GetAllFileStamps do Known.AddOrSetValue(LowerCase(Stamp.Path.Replace('/', '\')), True);
    AddUsersOfIndex(AReport, ExtractFileName(ADb),
      function(const AFile: TFoundFile): TArray<string>
      begin
        Result:= nil;
        if not Known.ContainsKey(LowerCase(AFile.Path)) then Exit;
        for var Use: TUnitUse in Store.FindUsersOfUnit(LowerCase(AFile.UnitName)) do Result:= Result + [Store.GetFilePath(Use.FileId)];
      end);
  finally
    Known.Free;
  end;
end;

function DoUnusedFiles(const AArgs: TArgs): Integer;
begin
  if AArgs.Apply then
  begin
    Writeln(ErrOutput, 'ERROR: ', ONLY_REPORT);
    Exit(EXIT_USAGE);
  end;
  var Folder: string:= AArgs.Path;
  var Project: string:= AArgs.ProjectPath;
  if TFile.Exists(Folder) or (Folder = '') then
  begin
    if Folder <> '' then Project:= Folder;
    Folder:= if Project = '' then '' else ExtractFileDir(TPath.GetFullPath(Project));
  end;
  if (Folder = '') or not TDirectory.Exists(Folder) or ((Project <> '') and not TFile.Exists(Project)) then
  begin
    Writeln(ErrOutput, 'ERROR: ', if Folder = '' then 'a folder or a project is needed' else 'not found: ' + IfThen(TDirectory.Exists(Folder), Project, Folder));
    Writeln(ErrOutput, USAGE);
    Exit(EXIT_USAGE);
  end;
  var Report: TUnusedFilesReport:= FindUnusedFiles(Folder, Project, LibraryFolders(AArgs, Project));
  if Report.Projects = nil then
  begin
    Writeln(ErrOutput, 'ERROR: ', Format(NO_PROJECT, [Report.Folder]));
    Exit(EXIT_USAGE);
  end;
  for var Db: string in AArgs.DbPaths do
    if not AddIndex(Report, Db) then Exit(EXIT_USAGE);
  if AArgs.AsJson then
  begin
    var Doc: TJSONObject:= ReportJson(Report);
    try
      Writeln(JsonDocText(Doc));
    finally
      Doc.Free;
    end;
  end
  else WriteReport(Report);
  Result:= EXIT_OK;
end;

end.
