unit DRagLint.CLI.RepoLookupLayer;

{ drag-lint 1.62 -- `repo gen-lookup-layer` (contract docs\superpowers\specs\2026-12-01-contracts-162.md sections 3
  and 4): plans, and with --apply writes, the lookup layer interface unit DLLookupLayerIntf.pas into --client-dir
  and, with --impl orm3, the ORM3 units. DRagLint.CLI.Repo resolves the repository path and dispatches here in ONE
  line. Generator: DRagLint.FieldRepo.LookupLayer. Owned by lane LOOKUP-LAYER. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_LOOKUPLAYER_SUBS = ', gen-lookup-layer';

/// <summary>True for the sub-verb this unit runs: gen-lookup-layer.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoLookupLayerVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsV162LaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_NAME)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoLookupLayerSub(const pSub: string): Boolean;

/// <summary>Runs `repo gen-lookup-layer`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one JSON object instead of text.</param>
/// <returns>0 done (dry run or written); 1 bad arguments, a repository or generator error, or --impl orm3 with a
/// folder inside \COMMON\OBJECTS (the message is on stderr).</returns>
/// <remarks>
/// Flags read from ParamStr: --client-dir (required), --server-dir, --impl none|orm3 (default none),
/// --table T[,T], --apply, --no-backup (the file backup is on by default, as gen-dataservice). Dry run unless --apply. No index is read (the uses clauses of the ORM3 units come
/// with their own generators). Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoLookupLayer.CommandLineFlag, DRagLint.CLI.RepoLookupLayer.JsonOf, DRagLint.CLI.RepoLookupLayer.PrintText, DRagLint.CLI.RepoLookupLayer.ReadOptions, DRagLint.FieldRepo.LookupLayer.PlanLookupLayer, DRagLint.FieldRepo.OrmGen.ApplyOrmChanges, DRagLint.FieldRepo.Schema.OpenRepository, System.Classes.TStringList.Create/0, Writeln</para>
/// <para>Returns: EXIT_FAIL; EXIT_OK</para>
/// <para>Catches: EInOutError (swallowed); EOrmGenError (swallowed); ERepoError (swallowed); EStreamError (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoLookupLayer.CommandLineFlag"/>
/// <seealso cref="DRagLint.CLI.RepoLookupLayer.JsonOf"/>
/// <seealso cref="DRagLint.CLI.RepoLookupLayer.PrintText"/>
/// <seealso cref="DRagLint.CLI.RepoLookupLayer.ReadOptions"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayer.PlanLookupLayer"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoLookupLayerVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, System.SysUtils,
  System.Classes,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.LookupLayer,
  DRagLint.FieldRepo.Schema;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  SUB_NAME = 'gen-lookup-layer';
  KIND_WORD: array [TOrmChangeKind] of string = ('new', 'changed', 'unchanged');
  STEP_ADD = 'add to ';
  STEP_OWNER = 'owner step:';

function IsRepoLookupLayerSub(const pSub: string): Boolean;
begin
  Result:= SameText(pSub, SUB_NAME);
end;

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result:= False;
  for VI:= 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result:= '';
  for VI:= 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(ParamStr(VI + 1));
end;

function ReadOptions: TLookupLayerOptions;
begin
  Result:= Default(TLookupLayerOptions);
  Result.ClientDir:= CommandLineValue('--client-dir');
  Result.ServerDir:= CommandLineValue('--server-dir');
  Result.Impl:= LowerCase(CommandLineValue('--impl'));
  Result.Impl:= if Result.Impl = '' then 'none' else Result.Impl;
  if Result.Impl = 'orm3' then Result.Impl:= 'orm'; { the old spelling stays accepted }
  Result.Tables:= CommandLineValue('--table').Split([','], TStringSplitOptions.ExcludeEmpty);
end;

{ An owner step is printed as `owner step: <text>` unless it already is a printed edit or an owner step. }
function StepLine(const pStep: string): string;
begin
  Result:= if pStep.StartsWith(STEP_ADD) or pStep.StartsWith(STEP_OWNER) then pStep else STEP_OWNER + ' ' + pStep;
end;

function JsonOf(const pPlan: TArray<TOrmFileChange>; pSteps: TStrings; pApply: Boolean;
  const pCounts: array of Integer; pWritten: Integer): string;
var
  Obj, Sum, Item: TJSONObject;
  Files, Steps: TJSONArray;
  C: TOrmFileChange;
  S: string;
begin
  Obj:= TJSONObject.Create;
  try
    Obj.AddPair('verb', SUB_NAME);
    Obj.AddPair('apply', TJSONBool.Create(pApply));
    Files:= TJSONArray.Create;
    for C in pPlan do
    begin
      Item:= TJSONObject.Create;
      Item.AddPair('kind', KIND_WORD[C.Kind]);
      Item.AddPair('file', C.FileName);
      Files.AddElement(Item);
    end;
    Obj.AddPair('files', Files);
    Steps:= TJSONArray.Create;
    for S in pSteps do
      Steps.Add(StepLine(S));
    Obj.AddPair('ownerSteps', Steps);
    Sum:= TJSONObject.Create;
    Sum.AddPair('new', TJSONNumber.Create(pCounts[Ord(ockNew)]));
    Sum.AddPair('changed', TJSONNumber.Create(pCounts[Ord(ockChanged)]));
    Sum.AddPair('unchanged', TJSONNumber.Create(pCounts[Ord(ockUnchanged)]));
    Sum.AddPair('written', TJSONNumber.Create(pWritten));
    Obj.AddPair('summary', Sum);
    Result:= Obj.ToJSON;
  finally
    Obj.Free;
  end;
end;

procedure PrintText(const pPlan: TArray<TOrmFileChange>; pSteps: TStrings; pApply: Boolean;
  const pCounts: array of Integer; pWritten: Integer);
var
  C: TOrmFileChange;
  S, Tail: string;
begin
  for C in pPlan do
    Writeln(KIND_WORD[C.Kind], ' ', C.FileName);
  if not pApply then
    for C in pPlan do
      if C.Kind = ockChanged then
        for S in OrmSplitLines(OrmChangeDiff(C)) do
          Writeln(S);
  for C in pPlan do
    if C.Kind = ockNew then
      Writeln('add to project: ', C.FileName);
  for S in pSteps do
    Writeln(StepLine(S));
  Tail:= if pApply then Format('%d written', [pWritten]) else 'dry run';
  Writeln(Format('repo %s: %d new, %d changed, %d unchanged; %d owner steps; %s',
    [SUB_NAME, pCounts[Ord(ockNew)], pCounts[Ord(ockChanged)], pCounts[Ord(ockUnchanged)], pSteps.Count, Tail]));
end;

function RunRepoLookupLayerVerb(const pSub, pPath: string; pJson: Boolean): Integer;
var
  Opt: TLookupLayerOptions;
  Conn: TFDConnection;
  Steps: TStringList;
  Plan: TArray<TOrmFileChange>;
  Counts: array [TOrmChangeKind] of Integer;
  Apply: Boolean;
  Written: Integer;
  C: TOrmFileChange;
begin
  Result:= EXIT_FAIL;
  Opt:= ReadOptions;
  Apply:= CommandLineFlag('--apply');
  Steps:= TStringList.Create;
  try
    try
      Conn:= OpenRepository(pPath, True);
      try
        Plan:= PlanLookupLayer(Conn, Opt, Steps);
      finally
        Conn.Free;
      end;
      Counts[ockNew]:= 0;
      Counts[ockChanged]:= 0;
      Counts[ockUnchanged]:= 0;
      for C in Plan do
        Inc(Counts[C.Kind]);
      Written:= 0;
      if Apply then
        Written:= ApplyOrmChanges(Plan, not CommandLineFlag('--no-backup'));
      if pJson then
        Writeln(JsonOf(Plan, Steps, Apply, Counts, Written))
      else
        PrintText(Plan, Steps, Apply, Counts, Written);
      Result:= EXIT_OK;
    except
      on E: ERepoError do
        Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      on E: EOrmGenError do
        Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      on E: EInOutError do
        Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      on E: EStreamError do
        Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
    end;
  finally
    Steps.Free;
  end;
end;

end.