unit DRagLint.Index.ProjectGroup;

/// <summary>Which indexes answer for a named group of projects.</summary>
/// <remarks>A group is written in the manifest ("indexes": {"groups": {"app": ["Client", "Server"]}}), is a .groupproj file, or is the word
/// `all` (every project section). A member without an index stays in the list with the command that builds it, so that no answer over a
/// group is shorter without saying so. The indexes of the platform library come with every group: they say where a library symbol is
/// declared, never who calls it.</remarks>

interface

uses
  DRagLint.Index.Manifest;

const
  /// <summary>The group of every project section; a group of that name in the manifest wins.</summary>
  GROUP_OF_ALL = 'all';

type
  /// <summary>One index of a group.</summary>
  TGroupMember = record
    /// <summary>The section name (several, comma separated, when they share an index), or the project's name for a .groupproj.</summary>
    Name: string;
    /// <summary>Full path of the index; '' when Problem is set.</summary>
    DbPath: string;
    /// <summary>The project file it is the index of; '' for a folder and a library.</summary>
    ProjectFile: string;
    /// <summary>True for a platform library: it answers declarations only.</summary>
    IsLibrary: Boolean;
    /// <summary>Why no index is known for the name; ''.</summary>
    Problem: string;
    /// <summary>The command that builds or renews the index; '' when none is known.</summary>
    Repair: string;
    /// <summary>What the reader should know of the choice of the index; ''. The index answers all the same.</summary>
    Remark: string;
  end;

  /// <summary>A group with its indexes.</summary>
  TProjectGroup = record
    /// <summary>The name as asked.</summary>
    Name: string;
    /// <summary>Projects in the order of the group, then the libraries.</summary>
    Members: TArray<TGroupMember>;
    /// <summary>Why there is no such group; then Members is empty.</summary>
    Error: string;
  end;

/// <summary>The project files a .groupproj lists.</summary>
/// <param name="pGroupFile">Path of the .groupproj.</param>
/// <returns>Full paths in file order; empty when the file does not exist.</returns>
function GroupProjectFiles(const pGroupFile: string): TArray<string>;

/// <summary>Says that the manifest does not decide which index a project has.</summary>
/// <param name="pSections">The sections that name the project.</param>
/// <returns>One phrase.</returns>
function SeveralSectionsText(const pSections: TArray<string>): string;

/// <summary>Finds a group and the index of each member.</summary>
/// <param name="pManifest">The manifest in force.</param>
/// <param name="pGroup">A group name (any case), the path of a .groupproj, or `all`.</param>
/// <param name="pPlatform">The platform of the library; '' = the manifest's default.</param>
/// <param name="pConfigPath">The --config the user gave, repeated in the repair commands; ''.</param>
/// <returns>The members; Error names the known groups when pGroup is none of them. Nothing is opened: a DbPath may not exist.</returns>
function ResolveProjectGroup(const pManifest: TIndexManifest; const pGroup, pPlatform, pConfigPath: string): TProjectGroup;

/// <summary>Reads the manifest that names the groups.</summary>
/// <param name="pConfigPath">A manifest file, or '' for the one in force here (beside the exe, with the one of the current folder).</param>
/// <param name="pManifest">The manifest; empty when it was not read.</param>
/// <returns>Why it could not be read; ''.</returns>
function LoadGroupManifest(const pConfigPath: string; out pManifest: TIndexManifest): string;

/// <summary>The group of the manifest a project's index belongs to.</summary>
/// <param name="pManifest">The manifest in force.</param>
/// <param name="pDbPath">The index.</param>
/// <returns>The first group with a section of this index; '' when no group names it.</returns>
function GroupOfIndex(const pManifest: TIndexManifest; const pDbPath: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.Index.Plan,
  DRagLint.Project.Resolver;

const
  GROUP_FILE_EXT = '.groupproj';

function GroupProjectFiles(const pGroupFile: string): TArray<string>;
begin
  Result:= nil;
  if (pGroupFile = '') or not TFile.Exists(pGroupFile) then
    Exit;
  var Dir:= ExtractFilePath(ExpandFileName(pGroupFile));
  for var Match in TRegEx.Matches(TSourceFile.ReadAllText(pGroupFile), '<Projects\s+Include="([^"]+)"', [roIgnoreCase]) do
    Result:= Result + [ExpandFileName(TPath.Combine(Dir, Match.Groups[1].Value))];
end;

function Quoted(const pText: string): string;
begin
  Result:= if pText.Contains(' ') then '"' + pText + '"' else pText;
end;

function SeveralSectionsText(const pSections: TArray<string>): string;
begin
  Result:= Format('several sections of the manifest name this project (%s): the index beside the project is asked', [string.Join(', ', pSections)]);
end;

function SectionMember(const pItem: TPlanSection; const pConfigPath: string): TGroupMember;
begin
  Result:= Default(TGroupMember);
  Result.Name:= pItem.Name;
  Result.DbPath:= ExpandFileName(pItem.DbPath);
  Result.IsLibrary:= pItem.Mode = smLibrary;
  if (pItem.Mode = smClosure) and (pItem.Roots <> nil) then
    Result.ProjectFile:= pItem.Roots[0];
  Result.Repair:= 'drag-lint index --all --only ' + Quoted(pItem.Name);
  if pItem.Platform <> '' then
    Result.Repair:= Result.Repair + ' --platform ' + pItem.Platform;
  if pConfigPath <> '' then
    Result.Repair:= Result.Repair + ' --config ' + Quoted(ExpandFileName(pConfigPath));
end;

{ Two names of one index are one member. }
procedure AddMember(var pGroup: TProjectGroup; const pMember: TGroupMember);
begin
  for var I:= 0 to High(pGroup.Members) do
    if (pMember.DbPath <> '') and SameText(pGroup.Members[I].DbPath, pMember.DbPath) then
    begin
      if not SameText(pGroup.Members[I].Name, pMember.Name) then
        pGroup.Members[I].Name:= pGroup.Members[I].Name + ', ' + pMember.Name;
      Exit;
    end;
  pGroup.Members:= pGroup.Members + [pMember];
end;

procedure AddSection(var pGroup: TProjectGroup; const pPlan: TIndexPlan; const pName, pConfigPath: string);
begin
  for var Item in pPlan.Items do
    if SameText(Item.Name, pName) then
    begin
      if Item.Mode <> smLibrary then
        AddMember(pGroup, SectionMember(Item, pConfigPath));
      Exit;
    end;
  var Unknown:= Default(TGroupMember);
  Unknown.Name:= pName;
  Unknown.Problem:= 'the manifest has no section of this name';
  pGroup.Members:= pGroup.Members + [Unknown];
end;

{ A project of a .groupproj: the section that owns it, else the index beside it. }
procedure AddProjectFile(var pGroup: TProjectGroup; const pManifest: TIndexManifest; const pPlan: TIndexPlan; const pProject, pConfigPath: string);
begin
  var Db: string;
  var Claimants: TArray<string>;
  var Match:= ResolveProjectDb(pManifest, pProject, Db, Claimants);
  if Match = pdmUnique then
    for var Item in pPlan.Items do
      if SameText(ExpandFileName(Item.DbPath), ExpandFileName(Db)) then
      begin
        AddMember(pGroup, SectionMember(Item, pConfigPath));
        Exit;
      end;
  var Member:= Default(TGroupMember);
  Member.Name:= TPath.GetFileNameWithoutExtension(pProject);
  Member.ProjectFile:= pProject;
  Member.DbPath:= TPath.Combine(ExtractFilePath(pProject), '_D-RAG\' + Member.Name + '.sqlite');
  Member.Repair:= Format('drag-lint index --project %s --db %s', [Quoted(pProject), Quoted(Member.DbPath)]);
  if Match = pdmAmbiguous then
    Member.Remark:= SeveralSectionsText(Claimants);
  AddMember(pGroup, Member);
end;

function UnknownGroupText(const pManifest: TIndexManifest; const pGroup: string): string;
begin
  var Names: TArray<string>:= nil;
  for var Group in pManifest.Groups do
    Names:= Names + [Group.Name];
  Result:= Format('no project group "%s": known are %s (every project section) and any .groupproj file. A group is written in the manifest: ' +
    '"indexes": {"groups": {"app": ["Client", "Server"]}}', [pGroup, string.Join(', ', Names + [GROUP_OF_ALL])]);
end;

{ The libraries of the platform; one that no section builds is a gap like a missing project. }
procedure AddLibraries(var pGroup: TProjectGroup; const pManifest: TIndexManifest; const pPlan: TIndexPlan; const pPlatform, pConfigPath: string);
begin
  var Count:= Length(pGroup.Members);
  for var Item in pPlan.Items do
    if Item.Mode = smLibrary then
      AddMember(pGroup, SectionMember(Item, pConfigPath));
  if Length(pGroup.Members) > Count then
    Exit;
  for var Section in pManifest.Sections do
    if Section.Source <> '' then
    begin
      var Missing:= Default(TGroupMember);
      Missing.Name:= 'library ' + pPlatform;
      Missing.IsLibrary:= True;
      Missing.Problem:= Format('no library section of the manifest has the platform %s', [pPlatform]);
      pGroup.Members:= pGroup.Members + [Missing];
      Exit;
    end;
end;

function ResolveProjectGroup(const pManifest: TIndexManifest; const pGroup, pPlatform, pConfigPath: string): TProjectGroup;
begin
  Result:= Default(TProjectGroup);
  Result.Name:= pGroup;
  var Platform:= if pPlatform <> '' then pPlatform else pManifest.Settings.DefaultPlatform;
  var Plan: TIndexPlan;
  var Resolver:= TProjectResolver.Create;
  try
    Plan:= ResolvePlan(pManifest, [Platform], Resolver);
  finally
    Resolver.Free;
  end;

  var IsKnown:= False;
  if SameText(TPath.GetExtension(pGroup), GROUP_FILE_EXT) then
  begin
    IsKnown:= TFile.Exists(pGroup);
    if not IsKnown then
      Result.Error:= 'project group file not found: ' + pGroup;
    for var Project in GroupProjectFiles(pGroup) do
      AddProjectFile(Result, pManifest, Plan, Project, pConfigPath);
  end
  else
  begin
    for var Group in pManifest.Groups do
      if SameText(Group.Name, pGroup) and not IsKnown then
      begin
        IsKnown:= True;
        for var Name in Group.Sections do
          AddSection(Result, Plan, Name, pConfigPath);
      end;
    if not IsKnown and SameText(pGroup, GROUP_OF_ALL) then
    begin
      IsKnown:= True;
      for var Item in Plan.Items do
        if Item.Mode = smClosure then
          AddMember(Result, SectionMember(Item, pConfigPath));
    end;
    if not IsKnown then
      Result.Error:= UnknownGroupText(pManifest, pGroup);
  end;
  if IsKnown and (Result.Members = nil) then
    Result.Error:= Format('project group "%s" names no project', [pGroup]);
  if Result.Error <> '' then
    Exit;
  AddLibraries(Result, pManifest, Plan, Platform, pConfigPath);
end;

function LoadGroupManifest(const pConfigPath: string; out pManifest: TIndexManifest): string;
begin
  pManifest:= Default(TIndexManifest);
  try
    pManifest:= if pConfigPath <> '' then TManifestIO.ParseText(TSourceFile.ReadAllText(pConfigPath), ExtractFilePath(TPath.GetFullPath(pConfigPath)))
      else TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    Result:= if pManifest.LoadError <> '' then pManifest.LoadError else TManifestIO.Validate(pManifest);
  except
    on E: Exception do
      Result:= E.Message;
  end;
end;

function GroupOfIndex(const pManifest: TIndexManifest; const pDbPath: string): string;
begin
  Result:= '';
  for var Group in pManifest.Groups do
    for var Member in ResolveProjectGroup(pManifest, Group.Name, '', '').Members do
      if not Member.IsLibrary and SameText(Member.DbPath, ExpandFileName(pDbPath)) then
        Exit(Group.Name);
end;

end.
