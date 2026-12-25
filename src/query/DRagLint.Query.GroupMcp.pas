unit DRagLint.Query.GroupMcp;

/// <summary>The MCP tools find_callers and get_impact when they are asked about a group of projects.</summary>

interface

uses
  System.JSON,
  System.SysUtils;

type
  /// <summary>The call cannot be answered as it is asked.</summary>
  EGroupTool = class(Exception);

/// <summary>Answers one tool call that has a "group" argument.</summary>
/// <param name="pTool">find_callers or get_impact.</param>
/// <param name="pArgs">The arguments of the call: group, name or qname, calls_only, depth.</param>
/// <returns>The text of `query find-callers --group` for find_callers, the JSON of `impact --group` for get_impact.</returns>
/// <exception cref="EGroupTool">No name, or the group is not known; the message says which groups are.</exception>
/// <remarks>Opens the indexes of the group for reading and closes them again. The session's own index is not used.</remarks>
function GroupToolText(const pTool: string; const pArgs: TJSONValue): string;

implementation

uses
  System.Math,
  DRagLint.Core.JsonFile,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.GroupCallers,
  DRagLint.Query.GroupImpact;

const
  IMPACT_TOOL = 'get_impact';
  IMPACT_DEPTH = 3;

function GroupToolText(const pTool: string; const pArgs: TJSONValue): string;
begin
  var Question:= Default(TGroupQuestion);
  Question.Name:= pArgs.GetValue<string>('qname', pArgs.GetValue<string>('name', ''));
  Question.CallsOnly:= pArgs.GetValue<Boolean>('calls_only', False);
  if Question.Name = '' then
    raise EGroupTool.CreateFmt('%s requires the name of a symbol', [pTool]);
  var Manifest: TIndexManifest;
  var Problem:= LoadGroupManifest('', Manifest);
  var Group:= Default(TProjectGroup);
  if Problem = '' then
  begin
    Group:= ResolveProjectGroup(Manifest, pArgs.GetValue<string>('group', ''), '', '');
    Problem:= Group.Error;
  end;
  if Problem <> '' then
    raise EGroupTool.CreateFmt('%s: %s', [pTool, Problem]);
  if pTool <> IMPACT_TOOL then
    Exit(GroupCallersToText(BuildGroupCallers(Group, Question, nil)));
  var Json:= GroupImpactToJson(BuildGroupImpact(Group, Question, Max(1, pArgs.GetValue<Integer>('depth', IMPACT_DEPTH)), nil));
  try
    Result:= JsonDocText(Json);
  finally
    Json.Free;
  end;
end;

end.
