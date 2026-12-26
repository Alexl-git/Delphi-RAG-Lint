unit DRagLint.CLI.RepoOrmRead;

{ drag-lint 2.9 -- lane FEV29-D: `repo read-orm`, the properties of hand-edited ORM units against the repository. The
  comparison is DRagLint.FieldRepo.OrmReadBack. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_ORMREAD_SUBS = ', read-orm';

/// <summary>True for the sub-verb this unit runs: read-orm.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoOrmReadVerb handles it.</returns>
function IsRepoOrmReadSub(const pSub: string): Boolean;

/// <summary>Runs `repo read-orm --code-dir DIR [--table T[,...]] [--size T.F=N[,S] ...] [--select FILE] [--dry-run]`.</summary>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one JSON document.</param>
/// <returns>0 = done; 1 = no repository, folder or table, or a read or write error; 2 = usage error or a --select line that
/// names no change that can be written. The message is on stderr.</returns>
/// <remarks>Every change is unchecked: only --select writes, and only to the repository. Without it the file is opened
/// read-only. Reads ParamStr; not thread-safe.</remarks>
function RunRepoOrmReadVerb(const pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.OrmReadBack,
  DRagLint.FieldRepo.Schema;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_NAME = 'read-orm';
  DRY_RUN_LINE = 'dry run: nothing written (every change is unchecked: name its id in --select <file>)';

type
  TOptions = record
    CodeDir: string;
    Tables: TArray<string>;
    Sizes: TArray<TFrOrmSize>;
    SelectFile: string;
    Write: Boolean;
    Json: Boolean;
  end;

function IsRepoOrmReadSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
end;

function CommandLineValues(const pFlag: string): TArray<string>;
var
  VI: Integer;
begin
  Result := nil;
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Result := Result + [ParamStr(VI + 1)];
end;

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

{ TABLE.FIELD=40 or TABLE.FIELD=12,3 }
function TryParseSize(const pText: string; out pSize: TFrOrmSize): Boolean;
var
  VParts, VNumbers: TArray<string>;
begin
  pSize := Default(TFrOrmSize);
  VParts := pText.Split(['=']);
  if (Length(VParts) <> 2) or (Pos('.', VParts[0]) < 2) then
    Exit(False);
  pSize.Path := Trim(VParts[0]);
  VNumbers := VParts[1].Split([',']);
  Result := (Length(VNumbers) in [1, 2]) and TryStrToInt(Trim(VNumbers[0]), pSize.Size) and (pSize.Size > 0);
  if Result and (Length(VNumbers) = 2) then
    Result := TryStrToInt(Trim(VNumbers[1]), pSize.Scale) and (pSize.Scale >= 0);
end;

function ReadOptions(pJson: Boolean; out pError: string): TOptions;
var
  VValues: TArray<string>;
  VText: string;
  VSize: TFrOrmSize;
begin
  pError := '';
  Result := Default(TOptions);
  Result.Json := pJson;
  VValues := CommandLineValues('--code-dir');
  if VValues = nil then
    pError := 'give the folder of the i<T> and u<T> units: --code-dir <folder>'
  else
    Result.CodeDir := VValues[0];
  for VText in CommandLineValues('--table') do
    Result.Tables := Result.Tables + VText.Split([',', ';', ' '], TStringSplitOptions.ExcludeEmpty);
  for VText in CommandLineValues('--size') do
    if TryParseSize(VText, VSize) then
      Result.Sizes := Result.Sizes + [VSize]
    else
      pError := '--size needs TABLE.FIELD=<length> or TABLE.FIELD=<precision>,<scale>, not ' + VText;
  VValues := CommandLineValues('--select');
  if VValues <> nil then
    Result.SelectFile := VValues[0]
  else if CommandLineFlag('--apply') and not CommandLineFlag('--dry-run') then
    pError := 'every change is unchecked, --apply alone writes nothing: name the ids in --select <file>';
  if (VValues <> nil) and not TFile.Exists(Result.SelectFile) then
    pError := 'the --select file does not exist: ' + Result.SelectFile;
  Result.Write := (VValues <> nil) and not CommandLineFlag('--dry-run');
end;

procedure PrintJson(const pPlan: TFrOrmReadPlan; const pPath: string; pApplied: Integer);
var
  VRoot: TJSONObject;
  VNotes: TJSONArray;
  VNote: string;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', SUB_NAME);
    VRoot.AddPair('repo', pPath);
    VRoot.AddPair('changeSet', TJSONObject.ParseJSONValue(RenderChangeSetJson(pPlan.ChangeSet)));
    VNotes := TJSONArray.Create;
    VRoot.AddPair('notes', VNotes);
    for VNote in pPlan.Notes do
      VNotes.Add(VNote);
    VRoot.AddPair('applied', TJSONNumber.Create(pApplied));
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

procedure ReadUnits(const pPath: string; const pOptions: TOptions);
var
  VRepo: TFDConnection;
  VPlan: TFrOrmReadPlan;
  VLog: TArray<string>;
  VLine: string;
begin
  VLog := nil;
  VRepo := OpenRepository(pPath, not pOptions.Write);
  try
    VPlan := PlanOrmRead(VRepo, pOptions.CodeDir, pOptions.Tables, pOptions.Sizes);
    if pOptions.Write then
      VLog := ApplyOrmRead(VRepo, VPlan, SelectChanges(VPlan.ChangeSet, TSourceFile.ReadAllLines(pOptions.SelectFile)));
  finally
    VRepo.Free;
  end;
  if pOptions.Json then
  begin
    PrintJson(VPlan, pPath, Length(VLog));
    Exit;
  end;
  for VLine in RenderChangeSetText(VPlan.ChangeSet) do
    Writeln(VLine);
  for VLine in VPlan.Notes do
    Writeln(VLine);
  for VLine in VLog do
    Writeln(VLine);
  Writeln(if pOptions.Write then 'applied: ' + IntToStr(Length(VLog)) + ' changes' else DRY_RUN_LINE);
end;

function RunRepoOrmReadVerb(const pPath: string; pJson: Boolean): Integer;
var
  VOptions: TOptions;
  VError: string;
begin
  VOptions := ReadOptions(pJson, VError);
  Result := EXIT_USAGE;
  if VError = '' then
    try
      if TFile.Exists(pPath) then
        ReadUnits(pPath, VOptions)
      else
        VError := 'the repository does not exist (run repo init first): ' + pPath;
      Result := if VError = '' then EXIT_OK else EXIT_FAIL;
    except
      on E: Exception do
      begin
        VError := E.Message;
        Result := if E is EFrChangeSetError then EXIT_USAGE else EXIT_FAIL;
      end;
    end;
  if VError <> '' then
    Writeln(ErrOutput, 'repo ', SUB_NAME, ': ', VError);
end;

end.
