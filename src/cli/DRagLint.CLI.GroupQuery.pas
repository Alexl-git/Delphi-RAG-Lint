unit DRagLint.CLI.GroupQuery;

/// <summary>`query find-callers --group`: who uses a symbol in every project of a group.</summary>

interface

uses
  DRagLint.CLI.Common;

/// <summary>Answers `query find-callers --group <name | x.groupproj | all>` with --name, --qname, or --in, --line and --col.</summary>
/// <param name="pArgs">The parsed arguments; UsagesGroup is set.</param>
/// <returns>0 = callers listed, 1 = none, 2 = the question or the group is wrong.</returns>
function DoQueryInGroup(const pArgs: TArgs): Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile,
  DRagLint.CLI.Support,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.GroupCallers;

const
  { what one row costs a reader, as the other answers of this verb are logged }
  TOKENS_PER_ROW = 15;
  USAGE = 'Usage: drag-lint query find-callers --name <X> | --qname <Unit.TType.Member> | --in <file> --line <L> [--col <C>] ' +
    '--group <name | x.groupproj | all> [--platform <p>] [--config <manifest>] [--calls-only] [--json]';

{ The manifest of --config, else the one in force; '' or why it was not read. }
function LoadManifest(const pConfigPath: string; out pManifest: TIndexManifest): string;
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

function DoQueryInGroup(const pArgs: TArgs): Integer;
begin
  var Question:= QuestionOf(pArgs);
  if (pArgs.SubCommand <> 'find-callers') or ((Question.Name = '') and ((Question.FilePath = '') or (Question.Line <= 0))) then
  begin
    ReportNotFoundFor(pArgs.AsJson, USAGE);
    Exit(2);
  end;
  if Length(pArgs.DbPaths) > 0 then
  begin
    ReportNotFoundFor(pArgs.AsJson, 'ERROR: find-callers: --group names the indexes itself; it does not take --db.');
    Exit(2);
  end;
  var Manifest: TIndexManifest;
  var Problem:= LoadManifest(pArgs.WorkspaceConfig, Manifest);
  if Problem <> '' then
  begin
    ReportNotFoundFor(pArgs.AsJson, 'ERROR: find-callers: the manifest did not load, so the group is unknown: ' + Problem);
    Exit(2);
  end;
  var Group:= ResolveProjectGroup(Manifest, pArgs.UsagesGroup, pArgs.CheckPlatform, pArgs.WorkspaceConfig);
  if Group.Error <> '' then
  begin
    ReportNotFoundFor(pArgs.AsJson, 'ERROR: find-callers: ' + Group.Error);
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
  LogReaderUsage('find-callers', Group.Members[0].DbPath, Length(Report.Callers) * TOKENS_PER_ROW, Files);
  Result:= 0;
end;

end.