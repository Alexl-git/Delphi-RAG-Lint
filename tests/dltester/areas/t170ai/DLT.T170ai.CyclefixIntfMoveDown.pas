unit DLT.T170ai.CyclefixIntfMoveDown;

/// <summary>Twin of run_cyclefix_intfmovedown.ps1 (recipe A3-a, plan 2026-10-25-cycles-fix-refusal-recipes): an INTERFACE uses entry between
/// two units of a cycle whose interface section uses nothing of the partner is MOVED down to the implementation uses or REMOVED, decided
/// from what the implementation needs, instead of refusing Part A with `unresolved-edge`; a lexical scan of the interface section keeps the
/// refusal (naming identifier and line) when it finds a use the index missed.</summary>
/// <remarks>Check for check with the runner (3 decided variants move / remove / comment x 12 checks + 6 checks of the refused `code` variant
/// = 42). Fixture tests\fixtures\cyclefix\intfmovedown copied to a TT4e6Fx scratch folder with Alpha.pas's {IMPL-USE} / {INTF-EXTRA} slots
/// filled; the follower is tools\follow-cycle-plan.ps1 as in the runner; builds go through TT4e6.GatedBat. Without RAD Studio the three
/// build checks of each decided variant (d4, d9, d10) pass with the runner's note (the runner skips them). Category t170ai.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_intfmovedown.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ai')]
  TDLT170aiCyclefixIntfMoveDownTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170aiCyclefixIntfMoveDownCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common,
  DLT.T170ai.Common;

type
  /// <summary>One refusal of `cycles --fix --format json`.</summary>
  TRefusal = record
    Kind: string;
    Symbol: string;
    Reason: string;
    Line: Integer;
  end;

  /// <summary>The runner's script state: the scratch folder and the check recorder.</summary>
  TIntfMoveDown = class  // dl:ok high-response@2e93 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
  strict private
    FFx: TT4e6Fx;
    FRec: TC4Rec;
    function NewCase(const pTag, pImplUse, pIntfExtra: string): string;
    function IndexCase(const pRoot, pTag: string): string;
    function Refusals(const pRoot, pDb: string): TArray<TRefusal>;
    function Out(const pArgs: array of string): string;
    procedure Decided(const pTag, pImplUse, pIntfExtra, pVerdict, pAfter: string);
  public
    /// <summary>Binds the scratch folder and the recorder.</summary>
    constructor Create(pFx: TT4e6Fx; pRec: TC4Rec);
    /// <summary>Runs the three decided variants and the refused `code` variant.</summary>
    procedure Run;
  end;

const
  FIXTURE = 'tests\fixtures\cyclefix\intfmovedown';
  PROJ = 'IntfMoveDown.dproj';
  PROG = 'IntfMoveDown';
  VARIANTS: array[0..2] of string = ('move', 'remove', 'comment');
  NOTE_NO_RAD = 'RAD Studio not installed: build checks skipped';
  WANT_MOVE = '**move** it from the interface uses to the implementation uses';
  WANT_REMOVE = '**remove** it from the interface uses';
  C_CODE_CTL1 = 'code ctl the {BAD} marker is in Alpha.pas';
  C_CODE_IDX = 'code indexed';
  C_CODE_CTL2 = 'code ctl the index records no use of BetaLimit in Alpha.pas';
  C_CODE_R1 = 'code r1 alpha -> beta is refused unresolved-edge';
  C_CODE_R2 = 'code r2 the refusal names BetaLimit';
  C_CODE_R3 = 'code r3 the refusal names line ';

function VerdictOf(const pTag: string): string;
begin
  Result:= (if pTag = 'remove' then 'remove' else 'move');
end;

/// <summary>The 12 check names of one decided variant, in print order (the d3 / d7 names carry the verdict).</summary>
function DecidedIds(const pTag: string): TArray<string>;
begin
  var V: string:= VerdictOf(pTag);
  Result:= [pTag + ' indexed', pTag + ' d1 no unresolved-edge refusal', pTag + ' d2 no refusal at all',
    pTag + ' d3 the plan says: ' + (if V = 'move' then WANT_MOVE else WANT_REMOVE), pTag + ' d4 the untouched copy builds',
    pTag + ' d5 the follower applies cycle 1 (exit 0)', pTag + ' d6 Alpha''s interface uses no longer names Beta',
    pTag + ' d7 Alpha''s implementation uses Beta: ' + (if V = 'move' then 'True' else 'False'), pTag + '-after indexed',
    pTag + ' d8 ' + (if V = 'remove' then 'no group remains' else 'an implementation-only group remains'),
    pTag + ' d9 the followed copy builds', pTag + ' d10 it prints what the untouched copy prints'];
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var T: string in VARIANTS do
    Result:= Result + DecidedIds(T);
  Result:= Result + [C_CODE_CTL1, C_CODE_IDX, C_CODE_CTL2, C_CODE_R1, C_CODE_R2, C_CODE_R3 + '<line>'];
end;

constructor TIntfMoveDown.Create(pFx: TT4e6Fx; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
end;

function TIntfMoveDown.NewCase(const pTag, pImplUse, pIntfExtra: string): string;
begin
  Result:= FFx.P(pTag);
  TT170ai.CopyFixture(FIXTURE, Result);
  var A: string:= TPath.Combine(Result, 'Alpha.pas');
  TFile.WriteAllText(A, TRegEx.Replace(TFile.ReadAllText(A, TEncoding.ASCII).Replace('{IMPL-USE}', pImplUse).Replace('{INTF-EXTRA}', pIntfExtra),
    '\r?\n', #13#10), TEncoding.ASCII);
end;

function TIntfMoveDown.IndexCase(const pRoot, pTag: string): string;
begin
  Result:= FFx.P(pTag + '.sqlite');
  var R: TC4Res:= FFx.IndexProject(TPath.Combine(pRoot, PROJ), Result);
  FRec.Add(pTag + ' indexed', R.Code = 0, 'exit=' + R.Code.ToString);
end;

function TIntfMoveDown.Out(const pArgs: array of string): string;
begin
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(pArgs).Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function TIntfMoveDown.Refusals(const pRoot, pDb: string): TArray<TRefusal>;
begin
  Result:= nil;
  var Text: string:= Out(['cycles', '--fix', '--build-timeout', '1800', '--project', TPath.Combine(pRoot, PROJ), '--db', pDb, '--no-compile',
    '--format', 'json']);
  var J: TJSONValue:= TJSONValue.ParseJSONValue(Text.Trim);
  try
    if J = nil then
      Exit;
    var Cycles: TJSONValue:= J.FindValue('cycles');
    if Cycles is not TJSONArray then
      Exit;
    for var C: TJSONValue in TJSONArray(Cycles) do
    begin
      var Rs: TJSONValue:= C.FindValue('refusals');
      if Rs is not TJSONArray then
        Continue;
      for var X: TJSONValue in TJSONArray(Rs) do
      begin
        var R: TRefusal;
        R.Kind:= C4Str(X, 'kind');
        R.Symbol:= C4Str(X, 'symbol');
        R.Reason:= C4Str(X, 'reason');
        R.Line:= C4Int(X, 'line');
        Result:= Result + [R];
      end;
    end;
  finally
    J.Free;
  end;
end;

procedure TIntfMoveDown.Decided(const pTag, pImplUse, pIntfExtra, pVerdict, pAfter: string);
begin
  var I: TArray<string>:= DecidedIds(pTag);
  var Root: string:= NewCase(pTag, pImplUse, pIntfExtra);
  var Db: string:= IndexCase(Root, pTag);
  var Refs: TArray<TRefusal>:= Refusals(Root, Db);
  var Ue: Integer:= 0;
  for var R: TRefusal in Refs do
    if R.Kind = 'unresolved-edge' then
      Inc(Ue);
  FRec.Add(I[1], Ue = 0);
  FRec.Add(I[2], Length(Refs) = 0);
  var PlanFile: string:= FFx.P(pTag + '-plan.out');
  var Plan: string:= Out(['cycles', '--db', Db, '--plan', '--library-db', 'none']);
  TFile.WriteAllBytes(PlanFile, TEncoding.UTF8.GetBytes(Plan));
  var Want: string:= (if pVerdict = 'move' then WANT_MOVE else WANT_REMOVE);
  FRec.Add(I[3], Plan.Contains('`Alpha.pas` / `Beta`') and Plan.Contains(Want));
  var Errs: string;
  var Out0: string:= '';
  if TT4eDcc.Available then
  begin
    FRec.Add(I[4], TT170ai.Build(FFx, Root, TPath.Combine(Root, PROJ), Errs), Errs);
    Out0:= TT170ai.ProgramOut(Root, PROG);
  end
  else
    FRec.Add(I[4], True, NOTE_NO_RAD);
  var Work: string:= FFx.P(pTag + '-followed');
  TDirectory.CreateDirectory(Work);
  for var F: string in TDirectory.GetFiles(Root) do
  begin
    var Ext: string:= TPath.GetExtension(F).ToLower;
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
      TFile.Copy(F, TPath.Combine(Work, TPath.GetFileName(F)), True);
  end;
  var Fo: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\follow-cycle-plan.ps1'), '-PlanFile', PlanFile,
    '-Cycle', '1', '-Root', Work], FFx.Work);
  FRec.Add(I[5], Fo.ExitCode = 0, TRegEx.Replace(Fo.Both.Trim, '\r?\n', ' | '));
  var At: string:= TFile.ReadAllText(TPath.Combine(Work, 'Alpha.pas'), TEncoding.ASCII);
  var ImplAt: Integer:= TRegEx.Match(At, '(?m)^implementation\b').Index - 1;  // TMatch.Index is 1-based, the runner's .NET Index is 0-based
  var Intf: string:= At.Substring(0, ImplAt);
  FRec.Add(I[6], not C4Rx(Intf, '(?m)^\s*,?\s*Beta\b'));
  var ImplUses: Boolean:= TRegEx.IsMatch(At.Substring(ImplAt), '^implementation\s+uses\s+Beta\s*;');
  FRec.Add(I[7], ImplUses = (pVerdict = 'move'));
  var Db2: string:= IndexCase(Work, pTag + '-after');
  var Cy: string:= Out(['cycles', '--db', Db2, '--library-db', 'none']);
  if pAfter = 'impl' then
    FRec.Add(I[9], C4Rx(Cy, '\[2 units\].*implementation-only'), TRegEx.Replace(Cy.Trim, '\r?\n', ' | '))
  else
    FRec.Add(I[9], C4Rx(Cy, 'No circular unit dependencies found'), TRegEx.Replace(Cy.Trim, '\r?\n', ' | '));
  if TT4eDcc.Available then
  begin
    var B1: Boolean:= TT170ai.Build(FFx, Work, TPath.Combine(Work, PROJ), Errs);
    FRec.Add(I[10], B1, Errs);
    var Out1: string:= TT170ai.ProgramOut(Work, PROG);
    FRec.Add(I[11], (Out1 <> AI_NO_EXE) and (Out1 = Out0), '''' + Out1.Trim + ''' vs ''' + Out0.Trim + '''');
  end
  else
  begin
    FRec.Add(I[10], True, NOTE_NO_RAD);
    FRec.Add(I[11], True, NOTE_NO_RAD);
  end;
end;

procedure TIntfMoveDown.Run;
begin
  Decided('move', 'BetaValue', '', 'move', 'impl');
  Decided('remove', '1', '', 'remove', 'none');
  Decided('comment', 'BetaValue', #13#10'{ BetaLimit is Beta''s; this comment is not a use }'#13#10'// BetaLimit'#13#10, 'move', 'impl');

  var Root: string:= NewCase('code', 'BetaValue', #13#10'{$IFDEF DRAGLINT_A3_NEVER}'#13#10'const'#13#10'  CAlias = BetaLimit; {BAD}'#13#10'{$ENDIF}'#13#10);
  var Src: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Root, 'Alpha.pas'), TEncoding.ASCII);
  var Bad: Integer:= 0;
  for var K: Integer:= 0 to High(Src) do
    if Src[K].Contains('{BAD}') then
      Bad:= K + 1;
  FRec.Add(C_CODE_CTL1, Bad > 0, 'line=' + Bad.ToString);
  var Db: string:= IndexCase(Root, 'code');
  var Q: string:= Out(['query', 'find-callers', '--name', 'BetaLimit', '--db', Db]);
  FRec.Add(C_CODE_CTL2, not C4Rx(Q, 'Alpha\.pas'), TRegEx.Replace(Q.Trim, '\r?\n', ' | '));
  var Refs: TArray<TRefusal>:= Refusals(Root, Db);
  var Ue: TArray<TRefusal>:= nil;
  var Shown: string:= '';
  for var R: TRefusal in Refs do
  begin
    Shown:= Shown + (if Shown = '' then '' else ' | ') + R.Kind + ' ' + R.Symbol;
    if (R.Kind = 'unresolved-edge') and (R.Symbol = 'alpha -> beta') then
      Ue:= Ue + [R];
  end;
  FRec.Add(C_CODE_R1, Length(Ue) = 1, Shown);
  if Length(Ue) = 1 then
  begin
    FRec.Add(C_CODE_R2, Ue[0].Reason.Contains('`BetaLimit`'), Ue[0].Reason);
    FRec.Add(C_CODE_R3 + '<line>', Ue[0].Line = Bad, 'line=' + Ue[0].Line.ToString);
  end
  else
  begin
    FRec.Add(C_CODE_R2, False, 'not reached: r1 failed');
    FRec.Add(C_CODE_R3 + '<line>', False, 'not reached: r1 failed');
  end;
end;

procedure TDLT170aiCyclefixIntfMoveDownTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170aiintfmovedown');
  try
    try
      var S: TIntfMoveDown:= TIntfMoveDown.Create(Fx, FRec);
      try
        S.Run;
      finally
        S.Free;
      end;
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170aiCyclefixIntfMoveDownTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aiCyclefixIntfMoveDownTest.T170aiCyclefixIntfMoveDownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170aiCyclefixIntfMoveDownCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170aiCyclefixIntfMoveDownTest);

end.
