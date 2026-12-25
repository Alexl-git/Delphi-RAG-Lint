unit DRagLint.CLI.GroupQuery;

/// <summary>`query find-callers --group` and `impact --group`: who uses a symbol in every project of a group.</summary>

interface

uses
  DRagLint.CLI.Common;

/// <summary>Answers `query find-callers --group <name | x.groupproj | all>` with --name, --qname, or --in, --line and --col.</summary>
/// <param name="pArgs">The parsed arguments; UsagesGroup is set.</param>
/// <returns>0 = callers listed, 1 = none, 2 = the question or the group is wrong.</returns>
function DoQueryInGroup(const pArgs: TArgs): Integer;

/// <summary>Answers `impact --qname <Q> --group <name | x.groupproj | all>`: the levels of callers over all projects of the group.</summary>
/// <param name="pArgs">The parsed arguments; UsagesGroup is set.</param>
/// <returns>0 = something is reached, 1 = nothing, 2 = the question or the group is wrong.</returns>
function DoImpactInGroup(const pArgs: TArgs): Integer;

implementation

uses
  System.SysUtils,
  System.JSON,
  DRagLint.Core.JsonFile,
  DRagLint.CLI.Support,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.GroupCallers,
  DRagLint.Query.GroupImpact;

const
  { what one row costs a reader, as the other answers of this verb are logged }
  TOKENS_PER_ROW = 15;
  CALLERS_VERB = 'find-callers';
  IMPACT_VERB = 'impact';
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

function DoQueryInGroup(const pArgs: TArgs): Integer;
begin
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
