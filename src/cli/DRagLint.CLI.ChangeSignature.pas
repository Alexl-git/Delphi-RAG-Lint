unit DRagLint.CLI.ChangeSignature;

// ---------------------------------------------------------------------------
// The command-line shape of `change-signature`: flags -> TChangeSignatureRequest, and the plan / refusal printed as
// text or JSON. The verb's routine (store, gate, write) is DoChangeSignature in DRagLint.CLI; the planner is
// DRagLint.Refactor.ChangeSignature. Pure functions here, so the flag parsing is tested without a database.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Refactor.ChangeSignature;

type
  /// <summary>The raw flag values of one change-signature call, as typed.</summary>
  TChangeSignatureFlags = record
    /// <summary>--name: the routine's qualified name, optionally with /N (the arity).</summary>
    Name: string;
    /// <summary>--add "decl=default": the new parameter and the value written at every call site; '' = not given.</summary>
    Add: string;
    /// <summary>--remove name: the parameter to remove; '' = not given.</summary>
    Remove: string;
    /// <summary>--order a,b,c: every parameter once, in the new order; '' = not given.</summary>
    Order: string;
    /// <summary>--position N: with --add, the 1-based place of the new parameter; '' = last.</summary>
    Position: string;
    /// <summary>--keep-default: with --add, also declare the parameter with its default (only when it is last).</summary>
    KeepDefault: Boolean;
  end;

/// <summary>Turns the flags into a planner request.</summary>
/// <param name="pFlags">The typed flag values.</param>
/// <param name="pRoots">The folders the plan may edit (the project's own roots); empty = no bound.</param>
/// <param name="pRequest">The request; valid only when the result is ''.</param>
/// <returns>'' when the flags are a complete request; else the usage error (no operation, two operations, an add
/// without "=value", a position that is not a positive number).</returns>
function BuildChangeSignatureRequest(const pFlags: TChangeSignatureFlags; const pRoots: TArray<string>;
  out pRequest: TChangeSignatureRequest): string;

/// <summary>The plan as one JSON document (schema change-signature/1).</summary>
/// <param name="pPlan">The plan or the refusal.</param>
/// <param name="pApplied">True after --apply wrote it; false for a plan print.</param>
/// <param name="pHint">2.5 AMBIGHINT25: the re-index hint of a refusal an index without the platform library may have caused; '' = none.</param>
/// <returns>An object: schema, target, operation, refused, refusal (stable code), reason, hint (only when pHint is not ''),
/// before, after, applied, callSites[], edits[] (file, line, col, endLine, endCol, text); the edits are empty when refused.</returns>
function ChangeSignaturePlanJson(const pPlan: TChangeSignaturePlan; pApplied: Boolean; const pHint: string = ''): string;  // dl:ok default-parameter@848c -- REVIEWED 2026-12-23 INT25-C: '' = no hint, the plain plan print

implementation

uses
  System.SysUtils, System.Classes, System.JSON,
  DRagLint.CLI.AmbigHint;

function SplitList(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var Part in pText.Split([',']) do
    if Trim(Part) <> '' then Result:= Result + [Trim(Part)];
end;

function OpWord(pOp: TChangeSignatureOp): string;
begin
  case pOp of
    csoAdd   : Result:= 'add';
    csoRemove: Result:= 'remove';
  else Result:= 'reorder';
  end;
end;

function OperationError(const pFlags: TChangeSignatureFlags): string;
begin
  var Given:= 0;
  if pFlags.Add <> '' then Inc(Given);
  if pFlags.Remove <> '' then Inc(Given);
  if pFlags.Order <> '' then Inc(Given);
  if pFlags.Name = '' then Exit('change-signature needs --name <QName>');
  if Given = 0 then Exit('change-signature needs one of --add "<decl>=<default>", --remove <param>, --order a,b,c');
  if Given > 1 then Exit('change-signature takes exactly one of --add, --remove, --order');
  Result:= '';
end;

function BuildChangeSignatureRequest(const pFlags: TChangeSignatureFlags; const pRoots: TArray<string>;
  out pRequest: TChangeSignatureRequest): string;
begin
  pRequest:= Default(TChangeSignatureRequest);
  Result:= OperationError(pFlags);
  if Result <> '' then Exit;
  pRequest.Target:= pFlags.Name;
  pRequest.Roots:= pRoots;
  if pFlags.Add <> '' then
  begin
    pRequest.Op:= csoAdd;
    var Eq:= Pos('=', pFlags.Add);
    if Eq <= 1 then Exit('--add needs "<decl>=<default>", e.g. --add "pTag: string=''x''"');
    pRequest.AddDecl:= Trim(Copy(pFlags.Add, 1, Eq - 1));
    pRequest.AddDefault:= Trim(Copy(pFlags.Add, Eq + 1, MaxInt));
    if pRequest.AddDefault = '' then Exit('--add needs a value after "=": it is written at every call site');
    pRequest.KeepDefault:= pFlags.KeepDefault;
    if pFlags.Position <> '' then
    begin
      if not TryStrToInt(pFlags.Position, pRequest.AddAt) or (pRequest.AddAt < 1) then
        Exit('--position needs a whole number from 1 (the new parameter''s place); leave it out for last');
    end;
  end
  else if pFlags.Remove <> '' then
  begin
    pRequest.Op:= csoRemove;
    pRequest.RemoveName:= Trim(pFlags.Remove);
  end
  else
  begin
    pRequest.Op:= csoReorder;
    pRequest.NewOrder:= SplitList(pFlags.Order);
  end;
end;

function ChangeSignaturePlanJson(const pPlan: TChangeSignaturePlan; pApplied: Boolean; const pHint: string): string;
const
  CIndent = 2;
begin
  var Doc:= TJSONObject.Create;
  try
    Doc.AddPair('schema', 'change-signature/1');
    Doc.AddPair('target', pPlan.Target);
    Doc.AddPair('operation', OpWord(pPlan.Op));
    Doc.AddPair('refused', TJSONBool.Create(pPlan.Refused));
    Doc.AddPair('refusal', ChangeSignatureRefusalCode(pPlan.Refusal));
    Doc.AddPair('reason', pPlan.Reason);
    if pHint <> '' then Doc.AddPair(AMBIG_HINT_FIELD, pHint);
    Doc.AddPair('before', pPlan.Before);
    Doc.AddPair('after', pPlan.After);
    Doc.AddPair('applied', TJSONBool.Create(pApplied));
    var Sites:= TJSONArray.Create;
    Doc.AddPair('callSites', Sites);
    for var S in pPlan.CallSites do
    begin
      var O:= TJSONObject.Create;
      O.AddPair('file', S.FilePath);
      O.AddPair('line', TJSONNumber.Create(S.Line));
      Sites.AddElement(O);
    end;
    var Edits:= TJSONArray.Create;
    Doc.AddPair('edits', Edits);
    for var E in pPlan.Edits do
    begin
      var O:= TJSONObject.Create;
      O.AddPair('file', E.FilePath);
      O.AddPair('line', TJSONNumber.Create(E.Line));
      O.AddPair('col', TJSONNumber.Create(E.Col));
      O.AddPair('endLine', TJSONNumber.Create(E.EndLine));
      O.AddPair('endCol', TJSONNumber.Create(E.EndCol));
      O.AddPair('text', E.Text);
      Edits.AddElement(O);
    end;
    if pPlan.NotSeen <> nil then
    begin
      var NotSeen:= TJSONArray.Create;
      Doc.AddPair('notSeen', NotSeen);
      for var Line: string in pPlan.NotSeen do NotSeen.Add(Line);
    end;
    Result:= Doc.Format(CIndent);
  finally
    Doc.Free;
  end;
end;

end.
