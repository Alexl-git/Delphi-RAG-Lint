unit DRagLint.CLI.GroupQuery;

/// <summary>`query find-callers --group` and `impact --group`: who uses a symbol in every project of a group.</summary>

interface

uses
  DRagLint.CLI.Common;

/// <summary>Answers `query find-callers --group <name | x.groupproj | all>` with --name, --qname, or --in, --line and --col, and
/// `query border-links --group <..>` with --qname, --name and --only.</summary>
/// <param name="pArgs">The parsed arguments; UsagesGroup is set.</param>
/// <returns>0 = callers or values listed, 1 = none, 2 = the question or the group is wrong.</returns>
function DoQueryInGroup(const pArgs: TArgs): Integer;

/// <summary>Answers `impact --qname <Q> --group <name | x.groupproj | all>`: the levels of callers over all projects of the group.</summary>
/// <param name="pArgs">The parsed arguments; UsagesGroup is set.</param>
/// <returns>0 = something is reached, 1 = nothing, 2 = the question or the group is wrong.</returns>
function DoImpactInGroup(const pArgs: TArgs): Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  DRagLint.Core.JsonFile,
  DRagLint.CLI.Support,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.BorderCandidates,
  DRagLint.Query.BorderLinks,  // dl:unit DRagLint.Query.BorderLinks accepted -- the state names belong to the query
  DRagLint.Query.GroupCallers,
  DRagLint.Query.GroupImpact;

const
  { what one row costs a reader, as the other answers of this verb are logged }
  TOKENS_PER_ROW = 15;
  CALLERS_VERB = 'find-callers';
  IMPACT_VERB = 'impact';
  BORDER_VERB = 'border-links';
  USAGE_BORDER = 'Usage: drag-lint query border-links --group <name | x.groupproj | all> [--qname <protocol | Unit.TEnum | Unit.CONSTANT | Unit.PREFIX*>] [--name <constant>] ' +
    '[--only linked,no-handler,no-sender,same-side,unused] [--platform <p>] [--config <manifest>] [--json]' + sLineBreak +
    '       drag-lint query border-links --candidates --group <name | x.groupproj | all> [--platform <p>] [--config <manifest>] [--json]';
  NO_PROTOCOL = 'no protocol is declared: find likely ones with --candidates, name the constants with --qname <Unit.TEnum | Unit.CONSTANT | Unit.PREFIX*>, or declare them in the manifest under indexes.protocols.';
  USAGE_CALLERS = 'Usage: drag-lint query find-callers --name <X> | --qname <Unit.TType.Member> | --in <file> --line <L> [--col <C>] ' +
    '--group <name | x.groupproj | all> [--platform <p>] [--config <manifest>] [--calls-only] [--json]';
  USAGE_IMPACT = 'Usage: drag-lint impact --qname <Unit.TType.Member> --group <name | x.groupproj | all> [--depth N] [--platform <p>] ' +
    '[--config <manifest>] [--format text|json]';

function QuestionOf(const pArgs: TArgs): TGroupQuestion;
begin
  Result:= Default(TGroupQuestion);
  Result.Name:= if pArgs.QName <> '' then pArgs.QName else pArgs.Name;
  if (Result.Name = '') and (pArgs.InFile <> '') then
    Result.FilePath:= ExpandFileName(pArgs.InFile);
  Result.Line:= pArgs.RefLine;
  Result.Col:= pArgs.RefCol;
  Result.CallsOnly:= pArgs.CallsOnly;
end;

{ The group the arguments name; Error says what is wrong with them. }
function GroupOfArgs(const pArgs: TArgs; const pVerb: string): TProjectGroup;
begin
  Result:= Default(TProjectGroup);
  if (Length(pArgs.DbPaths) > 0) or pArgs.AllProjects then
    Result.Error:= '--group names the indexes itself; it does not take --db or --all-projects.'
  else
  begin
    var Manifest: TIndexManifest;
    var Problem:= LoadGroupManifest(pArgs.WorkspaceConfig, Manifest);
    if Problem = '' then
      Result:= ResolveProjectGroup(Manifest, pArgs.UsagesGroup, pArgs.CheckPlatform, pArgs.WorkspaceConfig)
    else
      Result.Error:= 'the manifest did not load, so the group is unknown: ' + Problem;
  end;
  if Result.Error <> '' then
    Result.Error:= Format('ERROR: %s: %s', [pVerb, Result.Error]);
end;

procedure LogAnswer(const pVerb: string; const pGroup: TProjectGroup; const pFiles: TArray<string>);
begin
  LogReaderUsage(pVerb, pGroup.Members[0].DbPath, Length(pFiles) * TOKENS_PER_ROW, pFiles);
end;

{ The states --only names; False when a word is none of them. }
function TryStatesOf(const pArgs: TArgs; out pStates: TBorderStates): Boolean;
begin
  pStates:= if pArgs.OnlySections = nil then BORDER_STATES_DEFAULT else [];
  for var Word in pArgs.OnlySections do
  begin
    var At:= IndexText(Word, BORDER_STATE_NAMES);
    if At < 0 then
      Exit(False);
    Include(pStates, TBorderState(At));
  end;
  Result:= True;
end;

{ The likely protocols of a group; exit 1 = none. }
function ListCandidates(const pArgs: TArgs; const pManifest: TIndexManifest; const pGroup: TProjectGroup): Integer;
begin
  var Found:= FindBorderCandidates(pManifest, pGroup, nil);
  if pArgs.AsJson then
  begin
    var Json:= BorderCandidatesToJson(Found);
    try
      Writeln(JsonDocText(Json));
    finally
      Json.Free;
    end;
  end
  else
    Write(BorderCandidatesToText(Found));
  if Found.Rows = nil then
    Exit(1);
  var Files: TArray<string>:= nil;
  for var Row in Found.Rows do
    for var Place in Row.Example.Sent + Row.Example.Handled do
      Files:= Files + [Place.FilePath];
  LogAnswer(BORDER_VERB, pGroup, Files);
  Result:= 0;
end;

function DoBorderLinks(const pArgs: TArgs): Integer;
begin
  var States: TBorderStates;
  var Group:= Default(TProjectGroup);
  if TryStatesOf(pArgs, States) and not (pArgs.Candidates and ((pArgs.QName <> '') or (pArgs.Name <> '') or (pArgs.OnlySections <> nil))) then
    Group:= GroupOfArgs(pArgs, BORDER_VERB)
  else
    Group.Error:= USAGE_BORDER;
  var Manifest:= Default(TIndexManifest);
  if Group.Error = '' then
    Group.Error:= LoadGroupManifest(pArgs.WorkspaceConfig, Manifest);
  if (Group.Error = '') and pArgs.Candidates then
    Exit(ListCandidates(pArgs, Manifest, Group));
  var Protocols:= BorderProtocolsFor(Manifest, pArgs.QName);
  if (Group.Error = '') and (Protocols = nil) then
    Group.Error:= Format('ERROR: %s: %s', [BORDER_VERB, NO_PROTOCOL]);
  if Group.Error <> '' then
  begin
    ReportNotFoundFor(pArgs.AsJson, Group.Error);
    Exit(2);
  end;
  var Names: TArray<string>:= nil;
  if pArgs.Name <> '' then
    Names:= [pArgs.Name];
  var Report:= BuildBorderReport(Group, Protocols, Names, nil);
  if pArgs.AsJson then
  begin
    var Json:= BorderReportToJson(Report, States);
    try
      Writeln(JsonDocText(Json));
    finally
      Json.Free;
    end;
  end
  else
    Write(BorderReportToText(Report, States));
  var Files: TArray<string>:= nil;
  for var Protocol in Report.Protocols do
    for var Value in Protocol.Values do
      if Value.State in States then
        for var Place in Value.Sent + Value.Handled do
          Files:= Files + [Place.FilePath];
  LogAnswer(BORDER_VERB, Group, Files);
  Result:= if Files = nil then 1 else 0;
end;

function DoQueryInGroup(const pArgs: TArgs): Integer;
begin
  if pArgs.SubCommand = BORDER_VERB then
    Exit(DoBorderLinks(pArgs));
  var Question:= QuestionOf(pArgs);
  var Group:= Default(TProjectGroup);
  if (pArgs.SubCommand <> CALLERS_VERB) or ((Question.Name = '') and ((Question.FilePath = '') or (Question.Line <= 0))) then
    Group.Error:= USAGE_CALLERS
  else
    Group:= GroupOfArgs(pArgs, CALLERS_VERB);
  if Group.Error <> '' then
  begin
    ReportNotFoundFor(pArgs.AsJson, Group.Error);
    Exit(2);
  end;
  var Report:= BuildGroupCallers(Group, Question, nil);
  if pArgs.AsJson then
  begin
    var Json:= GroupCallersToJson(Report);
    try
      Writeln(JsonDocText(Json));
    finally
      Json.Free;
    end;
  end
  else
    Write(GroupCallersToText(Report));
  if Report.Callers = nil then
    Exit(1);
  var Files: TArray<string>:= nil;
  for var Caller in Report.Callers do
    Files:= Files + [Caller.FilePath];
  LogAnswer(CALLERS_VERB, Group, Files);
  Result:= 0;
end;

function DoImpactInGroup(const pArgs: TArgs): Integer;
begin
  var IsJson:= pArgs.AsJson or SameText(pArgs.Format, 'json');
  var Group:= Default(TProjectGroup);
  if (pArgs.QName = '') or (pArgs.Depth <= 0) then
    Group.Error:= USAGE_IMPACT
  else
    Group:= GroupOfArgs(pArgs, IMPACT_VERB);
  if Group.Error <> '' then
  begin
    ReportNotFoundFor(IsJson, Group.Error);
    Exit(2);
  end;
  var Report:= BuildGroupImpact(Group, QuestionOf(pArgs), pArgs.Depth, nil);
  if IsJson then
  begin
    var Json:= GroupImpactToJson(Report);
    try
      Writeln(JsonDocText(Json));
    finally
      Json.Free;
    end;
  end
  else
    Write(GroupImpactToText(Report));
  if Report.Levels = nil then
    Exit(1);
  var Files: TArray<string>:= nil;
  for var Level in Report.Levels do
    for var Row in Level.Rows do
      Files:= Files + [Row.FilePath];
  LogAnswer(IMPACT_VERB, Group, Files);
  Result:= 0;
end;

end.
