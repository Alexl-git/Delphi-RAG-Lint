unit DRagLint.Report.Knowledge;

{ drag-lint 2.9 -- lane KNOWMAP29: the knowledge map (`ask knowledge-map`): which units would be hard to take over because few people have
  changed them. A map of units at risk, never a ranking of people: it holds no total per person, and every form of the answer says what
  a commit history cannot tell. The units come from the index (DRagLint.Explorer.Store), the commits from DRagLint.Report.KnowledgeHistory. }

interface

uses
  System.SysUtils;

const
  /// <summary>A unit has a single owner when one person made at least this share of its commits, in percent.</summary>
  OWNER_PERCENT = 90;
  /// <summary>"The last 12 months": days before the newest commit read.</summary>
  RECENT_DAYS = 365;

type
  /// <summary>The map cannot be made; the message says why.</summary>
  EKnowledge = class(Exception);

  /// <summary>What is asked.</summary>
  TKnowledgeOptions = record
    /// <summary>The project index, full path.</summary>
    DbPath: string;
    /// <summary>The start of the history: '' = all, a day YYYY-MM-DD or a revision.</summary>
    Since: string;
    /// <summary>Name of the person who leaves; '' = not asked. With NoNames also a letter such as A2.</summary>
    IfLeaves: string;
    /// <summary>Letters instead of names.</summary>
    NoNames: Boolean;
  end;

  /// <summary>What one person did in one unit.</summary>
  TKnowledgePerson = record
    /// <summary>Position in TKnowledgeReport.Names.</summary>
    Person: Integer;
    /// <summary>Commits that added, changed or renamed the unit.</summary>
    Commits: Integer;
    /// <summary>How many of them are in the last 12 months.</summary>
    Recent: Integer;
    /// <summary>Time of the last one, seconds since 1970, UTC.</summary>
    Last: Int64;
  end;

  /// <summary>One unit of the project.</summary>
  TKnowledgeUnit = record
    /// <summary>Unit name.</summary>
    Name: string;
    /// <summary>Path below the project root with '/' separators. With NoNames never a folder outside the repository: a user folder can hold a name.</summary>
    RelPath: string;
    /// <summary>Full path; not shown in the text, the JSON and the page.</summary>
    Path: string;
    /// <summary>Line of the unit heading.</summary>
    Line: Integer;
    /// <summary>How many units of the project use it.</summary>
    UsedBy: Integer;
    /// <summary>All commits of the unit; 0 = the history says nothing about it.</summary>
    Commits: Integer;
    /// <summary>Those of the last 12 months.</summary>
    Recent: Integer;
    /// <summary>Time of the last commit; 0 when Commits is 0.</summary>
    Last: Int64;
    /// <summary>One person has at least OWNER_PERCENT of the commits and nobody else changed the unit in the last 12 months.</summary>
    SingleOwner: Boolean;
    /// <summary>The people, most commits first.</summary>
    People: TArray<TKnowledgePerson>;
    /// <summary>The share of one person.</summary>
    /// <param name="pPerson">An element of People.</param>
    /// <returns>Percent of Commits, rounded down.</returns>
    function Share(const pPerson: TKnowledgePerson): Integer;
  end;

  /// <summary>The map.</summary>
  TKnowledgeReport = record
    /// <summary>Name of the project.</summary>
    Project: string;
    /// <summary>The options it was made with.</summary>
    Options: TKnowledgeOptions;
    /// <summary>'git', 'hg' or 'git, hg'.</summary>
    Tools: string;
    /// <summary>Commits counted, commits left out as mechanical, renames followed.</summary>
    Commits, LeftOutCommits, Renames: Integer;
    /// <summary>Time of the oldest and the newest commit read.</summary>
    Oldest, Newest: Int64;
    /// <summary>Units that are not the project's own code, and own units that a generator wrote; neither is in Units.</summary>
    OutsideUnits, GeneratedUnits: Integer;
    /// <summary>The people as they are shown: names, or letters with NoNames. The order is the one in which Units names them and says nothing.</summary>
    Names: TArray<string>;
    /// <summary>The own units, most used first, then by path.</summary>
    Units: TArray<TKnowledgeUnit>;
    /// <summary>The person of IfLeaves: position in Names, or -1.</summary>
    Leaver: Integer;
    /// <summary>What a reader has to know about this history, one sentence each; may be empty.</summary>
    Notes: TArray<string>;
    /// <summary>The units that would have no other author without the person of IfLeaves.</summary>
    /// <returns>Positions in Units, ascending; empty when IfLeaves was not asked.</returns>
    function LeftAlone: TArray<Integer>;
    /// <summary>The units with a single owner.</summary>
    /// <returns>Positions in Units, ascending: the most used unit first.</returns>
    function SingleOwners: TArray<Integer>;
    /// <summary>The units about which the history says nothing.</summary>
    /// <returns>Positions in Units, ascending.</returns>
    function WithoutHistory: TArray<Integer>;
    /// <summary>How each number is made.</summary>
    /// <returns>One line per number.</returns>
    function Formulas: TArray<string>;
    /// <summary>What the map is and what its numbers cannot tell.</summary>
    /// <returns>One sentence per line; the first says what the map is.</returns>
    class function Limits: TArray<string>; static;
  end;

/// <summary>Reads the index and the history and makes the map.</summary>
/// <param name="pOptions">What is asked.</param>
/// <returns>The map; the same index and history give the same map.</returns>
/// <exception cref="EKnowledge">No working copy, a log that cannot be read, an unknown start, no commit that touches a unit, or a person
/// who changed no unit. With NoNames the message holds no name.</exception>
/// <exception cref="Exception">The file is not a readable index, or holds no unit of the project (EExplorerNoUnits).</exception>
/// <remarks>Read-only. Runs git / hg.</remarks>
function BuildKnowledge(const pOptions: TKnowledgeOptions): TKnowledgeReport;

implementation

uses
  System.StrUtils, System.IOUtils, System.DateUtils, System.Math, System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Core.Encoding, DRagLint.Explorer.Store, DRagLint.Report.AuthorNames, DRagLint.Report.KnowledgeHistory, DRagLint.Report.ChangeHistory,
  DRagLint.V156.OOB1.Support;

const
  PERCENT = 100;
  NOBODY = -1;
  NAMES_SHOWN = 20;
  TLB_TAIL = '_TLB.pas';
  { the reason holds a folder, and a folder can hold the name of a person }
  HIDDEN_REFUSAL = 'the history of the units cannot be read (no git or hg repository, or an unknown --since); ask without --no-names to see the reason';
  HIDDEN_PROBLEM = 'a part of the history could not be read or is missing; ask without --no-names to see the reason';

{ TKnowledgeUnit }

function TKnowledgeUnit.Share(const pPerson: TKnowledgePerson): Integer;
begin
  Result:= if Commits = 0 then 0 else pPerson.Commits * PERCENT div Commits;
end;

{ TKnowledgeReport }

function TKnowledgeReport.LeftAlone: TArray<Integer>;
begin
  Result:= nil;
  if Leaver <> NOBODY then
    for var I:= 0 to High(Units) do
      if (Length(Units[I].People) = 1) and (Units[I].People[0].Person = Leaver) then
        Result:= Result + [I];
end;

function TKnowledgeReport.SingleOwners: TArray<Integer>;
begin
  Result:= nil;
  for var I:= 0 to High(Units) do
    if Units[I].SingleOwner then
      Result:= Result + [I];
end;

function TKnowledgeReport.WithoutHistory: TArray<Integer>;
begin
  Result:= nil;
  for var I:= 0 to High(Units) do
    if Units[I].Commits = 0 then
      Result:= Result + [I];
end;

function TKnowledgeReport.Formulas: TArray<string>;
begin
  Result:= [
    'share = commits of the person that touched the unit * 100 / all commits that touched it, rounded down',
    Format('last 12 months = the %d days up to the newest commit read (%s to %s), not up to today', [RECENT_DAYS, UnixDay(Newest - Int64(RECENT_DAYS) * SecsPerDay), UnixDay(Newest)]),
    Format('single owner = one person has a share of at least %d %% and nobody else touched the unit in the last 12 months', [OWNER_PERCENT]),
    'used by = units of this project that name the unit in a uses clause; the lists put the most used unit first, then go by path',
    'if a person leaves = units whose counted commits are all of that person',
    'commits = no merges and no commit that touches more than 40 files; a rename is followed where git or hg reports one'];
end;

class function TKnowledgeReport.Limits: TArray<string>;
begin
  Result:= [
    'A map of units at risk: it shows where few people have changed the code, so that the team can spread the knowledge in time. It is no measure of people and must not be used as one.',
    'A commit says who saved a change, not who understands the code: reading, reviews, talks, pair work and design leave no trace here.',
    'A long and a short change count the same, and one way of working makes many commits where another makes one.',
    'Only the .pas file counts, not its form file. Code that came in by import or was moved between files belongs to the person who committed it.',
    'The history does not say who has left already, or who is about to.'];
end;

{ The source of a unit that a tool wrote: a type library import, or a heading that names the generator and forbids editing. }
function IsGenerated(const pPath: string): Boolean;
begin
  if EndsText(TLB_TAIL, pPath) then
    Exit(True);
  if not TFile.Exists(pPath) then
    Exit(False);
  Result:= IsGeneratedUnitHeader(TEncoding.ANSI.GetString(TSourceFile.ReadAllBytes(pPath)).Split([#10]));
end;

function PeopleOf(const pCommits: TArray<TAuthorCommit>; pRecentFrom: Int64): TArray<TKnowledgePerson>;
begin
  var Places:= TDictionary<Integer, Integer>.Create;
  try
    Result:= nil;
    for var C in pCommits do
    begin
      var At: Integer;
      if not Places.TryGetValue(C.Author, At) then
      begin
        At:= Length(Result);
        Places.Add(C.Author, At);
        SetLength(Result, At + 1);
        Result[At]:= Default(TKnowledgePerson);
        Result[At].Person:= C.Author;
      end;
      Inc(Result[At].Commits);
      Inc(Result[At].Recent, Ord(C.TimeUnix >= pRecentFrom));
      Result[At].Last:= Max(Result[At].Last, C.TimeUnix);
    end;
  finally
    Places.Free;
  end;
end;

procedure SortPeople(var pPeople: TArray<TKnowledgePerson>; const pNames: TArray<string>);
begin
  TArray.Sort<TKnowledgePerson>(pPeople, TComparer<TKnowledgePerson>.Construct(
    function(const pA, pB: TKnowledgePerson): Integer
    begin
      Result:= pB.Commits - pA.Commits;
      if Result = 0 then
        Result:= CompareValue(pB.Last, pA.Last);
      if Result = 0 then
        Result:= CompareStr(pNames[pA.Person], pNames[pB.Person]);
    end));
end;

procedure FillUnit(var pUnit: TKnowledgeUnit; pHistory: TKnowledgeHistory; pFile: Integer; const pNames: TArray<string>);
begin
  var RecentFrom:= pHistory.Newest - Int64(RECENT_DAYS) * SecsPerDay;
  pUnit.People:= PeopleOf(pHistory.CommitsOf(pFile), RecentFrom);
  SortPeople(pUnit.People, pNames);
  for var P in pUnit.People do
  begin
    Inc(pUnit.Commits, P.Commits);
    Inc(pUnit.Recent, P.Recent);
    pUnit.Last:= Max(pUnit.Last, P.Last);
  end;
  pUnit.SingleOwner:= (pUnit.Commits > 0) and (pUnit.People[0].Commits * PERCENT >= OWNER_PERCENT * pUnit.Commits)
    and (pUnit.People[0].Recent = pUnit.Recent);
end;

{ The people get their numbers in the order in which the finished list names them: no number tells who commits most or came first. }
procedure NumberPeople(var pReport: TKnowledgeReport; const pNames: TArray<string>; pLeaver: Integer);
begin
  var Places:= TDictionary<Integer, Integer>.Create;
  try
    for var U:= 0 to High(pReport.Units) do
      for var P:= 0 to High(pReport.Units[U].People) do
      begin
        var Old:= pReport.Units[U].People[P].Person;
        var At: Integer;
        if not Places.TryGetValue(Old, At) then
        begin
          At:= Length(pReport.Names);
          Places.Add(Old, At);
          pReport.Names:= pReport.Names + [if pReport.Options.NoNames then AuthorLetter(At) else pNames[Old]];
        end;
        pReport.Units[U].People[P].Person:= At;
      end;
    if not Places.TryGetValue(pLeaver, pReport.Leaver) then
      pReport.Leaver:= NOBODY;
  finally
    Places.Free;
  end;
end;

{ --if-leaves: a letter is taken only when letters are shown, and a real name goes first. }
procedure CheckLeaver(var pReport: TKnowledgeReport);
begin
  if (pReport.Options.IfLeaves = '') or (pReport.Leaver <> NOBODY) then
    Exit;
  if pReport.Options.NoNames then
  begin
    for var I:= 0 to High(pReport.Names) do
      if SameText(pReport.Names[I], pReport.Options.IfLeaves.Trim) then
        pReport.Leaver:= I;
    if pReport.Leaver = NOBODY then
      raise EKnowledge.CreateFmt('the person of --if-leaves changed no unit in this history; the people are %s to %s', [AuthorLetter(0), AuthorLetter(High(pReport.Names))]);
    Exit;
  end;
  var Known:= Copy(pReport.Names);
  TArray.Sort<string>(Known, TIStringComparer.Ordinal);
  raise EKnowledge.CreateFmt('no person named "%s" changed a unit in this history; it knows %s%s', [pReport.Options.IfLeaves, string.Join(', ', Copy(Known, 0, NAMES_SHOWN)),
    if Length(Known) > NAMES_SHOWN then Format(' and %d more', [Length(Known) - NAMES_SHOWN]) else '']);
end;

{ The path for a report that is passed on: below the common folder of the units when that lies in the repository, else below the folder
  of the repository, else the file name alone. }
function PathToPassOn(const pPath, pCommonRoot, pRepository: string): string;
begin
  if pRepository = '' then
    Exit(ExtractFileName(pPath));
  var Root:= IncludeTrailingPathDelimiter(pRepository);
  if StartsText(Root, IncludeTrailingPathDelimiter(pCommonRoot)) then
    Root:= IncludeTrailingPathDelimiter(pCommonRoot);
  Result:= if StartsText(Root, pPath) then pPath.Substring(Length(Root)).Replace('\', '/') else ExtractFileName(pPath);
end;

function BuildKnowledge(const pOptions: TKnowledgeOptions): TKnowledgeReport;
begin
  Result:= Default(TKnowledgeReport);
  Result.Options:= pOptions;
  var Model:= LoadExplorerModel(pOptions.DbPath);
  Result.Project:= Model.Project;
  Result.OutsideUnits:= Model.LeftOut;
  var Files: TArray<string>:= nil;
  for var U in Model.Units do
  begin
    if IsGenerated(U.Path) then
    begin
      Inc(Result.GeneratedUnits);
      Continue;
    end;
    var Row:= Default(TKnowledgeUnit);
    Row.Name:= U.Name;
    Row.RelPath:= U.RelPath;
    Row.Path:= U.Path;
    Row.Line:= U.Line;
    Row.UsedBy:= U.Users;
    Result.Units:= Result.Units + [Row];
    Files:= Files + [U.Path];
  end;
  var History:= TKnowledgeHistory.Create(Files);
  try
    History.Load(pOptions.Since);
    if History.Tools = '' then
      raise EKnowledge.Create(if pOptions.NoNames then HIDDEN_REFUSAL else if Length(History.Problems) > 0 then History.Problems[0] else 'no unit of this index has a source file on disk');
    Result.Tools:= History.Tools;
    Result.Commits:= History.Commits;
    Result.LeftOutCommits:= History.LeftOut;
    Result.Renames:= History.Renames;
    Result.Oldest:= History.Oldest;
    Result.Newest:= History.Newest;
    var Names:= History.Names.Names;
    var Touched:= False;
    for var I:= 0 to High(Result.Units) do
    begin
      FillUnit(Result.Units[I], History, I, Names);
      if pOptions.NoNames then
        Result.Units[I].RelPath:= PathToPassOn(Result.Units[I].Path, Model.Root, History.RootOf(I));
      Touched:= Touched or (Result.Units[I].Commits > 0);
    end;
    if not Touched then
      raise EKnowledge.CreateFmt('no counted commit%s touches a unit of this index', [if pOptions.Since = '' then '' else ' since ' + pOptions.Since]);
    TArray.Sort<TKnowledgeUnit>(Result.Units, TComparer<TKnowledgeUnit>.Construct(
      function(const pA, pB: TKnowledgeUnit): Integer
      begin
        Result:= pB.UsedBy - pA.UsedBy;
        if Result = 0 then
          Result:= CompareStr(pA.RelPath.ToLowerInvariant, pB.RelPath.ToLowerInvariant);
      end));
    NumberPeople(Result, Names, if pOptions.IfLeaves = '' then NOBODY else History.Names.Find(pOptions.IfLeaves));
    CheckLeaver(Result);
    Result.Notes:= History.Problems;
    if pOptions.NoNames and (Length(Result.Notes) > 0) then
      Result.Notes:= [HIDDEN_PROBLEM];
    if History.Names.SharedAddresses > 0 then
      Result.Notes:= Result.Notes + [Format('%d address(es) were used under more than one name: one person may be counted as several. A .mailmap file in the root of the repository joins them',
        [History.Names.SharedAddresses])];
  finally
    History.Free;
  end;
end;

end.
