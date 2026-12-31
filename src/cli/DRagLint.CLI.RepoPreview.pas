unit DRagLint.CLI.RepoPreview;

{ drag-lint 2.14 -- lane PREVIEW315: `repo preview-change`, what a change of one field touches. Read-only. }

interface

const
  /// <summary>The sub-verb for the list of `repo`.</summary>
  REPO_PREVIEW_SUBS = ', preview-change';

/// <summary>True for the sub-verb of this unit.</summary>
/// <param name="pSub">The word behind `repo`.</param>
/// <returns>Any case.</returns>
function IsRepoPreviewSub(const pSub: string): Boolean;

/// <summary>`repo preview-change`: reads its own flags from the command line.</summary>
/// <param name="pRepoFile">The repository; a missing file is refused.</param>
/// <param name="pProject">--project; '' = none.</param>
/// <param name="pConnection">--connection; '' = the database is not asked.</param>
/// <param name="pOutFile">--output; '' = standard output.</param>
/// <param name="pJson">--json.</param>
/// <returns>0 answered, 1 the file cannot be written or something failed, 2 refused: bad arguments, no such field, no change.</returns>
function RunRepoPreviewVerb(const pRepoFile, pProject, pConnection, pOutFile: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils, System.IOUtils, FireDAC.Comp.Client, DRagLint.Core.CmdArgs, DRagLint.CLI.ConsumerDbs, DRagLint.CLI.Common, DRagLint.CLI.RepoBackup,
  DRagLint.Index.Manifest, DRagLint.Sql.FbConnString, DRagLint.FieldRepo.BreakingRows, DRagLint.FieldRepo.Schema, DRagLint.Report.ChangePreview,
  DRagLint.Report.ChangePreview.Repo, DRagLint.Report.ChangePreview.Index, DRagLint.Report.ChangePreview.Text, DRagLint.Report.ChangePreview.Html;

const
  SUB_VERB = 'preview-change';
  EXIT_ANSWERED = 0;
  EXIT_FAILED = 1;
  EXIT_REFUSED = 2;
  DEFAULT_PLACES = 20;

type
  TPreviewArgs = record
    Field: string;
    Change: string;
    IndexFile: string;
    Connection: string;
    OutFile: string;
    AsJson: Boolean;
    AsHtml: Boolean;
    MaxRows: Integer;
    MaxPlaces: Integer;
  end;

function IsRepoPreviewSub(const pSub: string): Boolean;
begin
  Result:= SameText(pSub, SUB_VERB);
end;

{ The value behind a flag; the number of times it is there. }
function FlagValue(const pFlag: string; out pTimes: Integer): string;
begin
  Result:= '';
  pTimes:= 0;
  for var I: Integer:= 1 to ParamCount do
  begin
    if not SameText(ParamStr(I), pFlag) then Continue;
    Inc(pTimes);
    if I < ParamCount then Result:= ParamStr(I + 1);
  end;
end;

function NumberFlag(const pFlag: string; pDefault: Integer): Integer;
var
  Times: Integer;
begin
  var Value: string:= FlagValue(pFlag, Times);
  if Times = 0 then Exit(pDefault);
  if not TryStrToInt(Value, Result) or (Result < 0) then raise EPreviewRefused.CreateFmt('%s takes a number from 0', [pFlag]);
end;

{ --db when given, else the index the manifest names for the project; '' = the project has none. }
function IndexOf(const pProject: string): string;
var
  Times: Integer;
  Claimants: TArray<string>;
begin
  Result:= FlagValue('--db', Times);
  if Times > 0 then
  begin
    if not FileExists(Result) then raise EPreviewRefused.Create('no such index: ' + Result);
    Exit;
  end;
  if pProject = '' then Exit;
  if ResolveOwnProjectDb(LoadManifestForProject(ExtractFilePath(ParamStr(0)), pProject), pProject, Result, Claimants) <> pdmUnique then Result:= '';
  if not FileExists(Result) then Result:= '';
end;

function ReadArgs(const pProject, pConnection, pOutFile: string; pJson: Boolean): TPreviewArgs;
var
  Times: Integer;
begin
  Result:= Default(TPreviewArgs);
  Result.Field:= FlagValue('--field', Times);
  if Times <> 1 then raise EPreviewRefused.Create('give one --field TABLE.FIELD');
  Result.Change:= FlagValue('--change', Times);
  if Times = 0 then raise EPreviewRefused.Create('give the change: --change "type=VARCHAR(20)"');
  if Times > 1 then raise EPreviewRefused.Create('one --change per run: two changes can hide each other');
  Result.MaxRows:= NumberFlag('--max-rows', BREAKING_ROWS_DEFAULT);
  Result.MaxPlaces:= NumberFlag('--max-places', DEFAULT_PLACES);
  Result.AsJson:= pJson;
  FlagValue('--html', Times);
  Result.AsHtml:= Times > 0;
  Result.OutFile:= pOutFile;
  Result.Connection:= pConnection;
  if Result.AsHtml and Result.AsJson then raise EPreviewRefused.Create('--json and --html exclude each other');
  if Result.AsHtml and (pOutFile = '') then raise EPreviewRefused.Create('--html needs --output <file.html>');
  Result.IndexFile:= IndexOf(pProject);
end;

function BuildPreview(const pArgs: TPreviewArgs; const pRepoFile: string): TChangePreview;
var
  Limits: TArray<string>;
begin
  Result:= Default(TChangePreview);
  Result.Change:= ParseFieldChange(pArgs.Field, pArgs.Change);
  Result.RepoFile:= pRepoFile;
  Result.IndexFile:= pArgs.IndexFile;
  var Repo: TFDConnection:= OpenRepository(pRepoFile, True);
  try
    var Known: TPreviewRepo:= ReadRepoPlaces(Repo, Result.Change);
    Result.Places:= Known.Places;
    if pArgs.Connection <> '' then
    begin
      RequireFbConnectionSafe(pArgs.Connection);
      Result.Places:= Result.Places + ReadDatabasePlaces(pArgs.Connection, Known, Result.Change, pArgs.MaxRows, Result.Database, Limits);
      Result.Limits:= Result.Limits + Limits;
    end
    else if not Result.Change.IsLook then
    begin
      Result.NotLookedAt:= [pgDatabase];
      if Result.Change.CanMeetRows then Include(Result.NotLookedAt, pgRows);
    end;
  finally
    Repo.Free;
  end;
  if pArgs.IndexFile = '' then
    Result.NotLookedAt:= Result.NotLookedAt + [pgField, pgControl, pgGrid, pgLookup, pgEvent, pgCode, pgSql, pgOrm, pgService]
  else
  begin
    Result.Places:= Result.Places + ReadIndexPlaces(pArgs.IndexFile, Result.Change, Limits);
    Result.Limits:= Result.Limits + Limits;
  end;
  Result.Judge;
end;

function WriteAnswer(const pText, pOutFile: string): Integer;
begin
  Result:= EXIT_ANSWERED;
  if pOutFile = '' then
  begin
    Writeln(pText.TrimRight);
    Exit;
  end;
  TFile.WriteAllText(pOutFile, pText, TUTF8Encoding.Create(False));
  Writeln(pOutFile);
end;

function RunRepoPreviewVerb(const pRepoFile, pProject, pConnection, pOutFile: string; pJson: Boolean): Integer;
begin
  try
    var Args: TPreviewArgs:= ReadArgs(pProject, pConnection, pOutFile, pJson);
    if not FileExists(pRepoFile) then raise EPreviewRefused.Create('the repository does not exist: ' + pRepoFile);
    var Preview: TChangePreview:= BuildPreview(Args, pRepoFile);
    var Text: string:= if Args.AsHtml then PreviewHtml(Preview) else if Args.AsJson then PreviewJson(Preview) else PreviewText(Preview, Args.MaxPlaces);
    Result:= WriteAnswer(Text, Args.OutFile);
  except
    on E: EPreviewRefused do
    begin
      Writeln(ErrOutput, 'repo preview-change: ', E.Message);
      Result:= EXIT_REFUSED;
    end;
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo preview-change: ', ScrubSecrets(E.Message, pConnection));
      Result:= EXIT_FAILED;
    end;
  end;
end;

end.
