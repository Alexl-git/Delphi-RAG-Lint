unit DLT.T4as5.V152Hbfix;

/// <summary>Twin of run_v152_HBFIX.ps1 (lane HBFIX, 1.52): check-init fixes from the HBMEASURE soak -- H1 a field written only through a `write FField` property is a writer, H2 a counting DFM-stream writer stands for the inherited form constructor, F5 zero judged uses say so, H3 `--max-seconds` (a spent cap answers MAY-BE-UNSET with reason budget, bad values exit 2) and the `--help` line.</summary>
/// <remarks>The 37 checks of the runner and one case more (3 fixture indexes, 16 cases x (answer, exit), 2 usage errors, the help line, the comparator control), in the runner's order. Each answer is compared with TDLHb.Compare (the case-table engine of areas\t2a3); the runner's counting-writer line and budget.timed_out checks are added here. Every engine call is spawned. Fixtures: tests\fixtures\happens-before\fields-property, fields-samewrite, fields-dfm. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_HBFIX.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V152HbfixTest = class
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
    procedure T5HbfixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T2a3.Hb,
  DLT.T4as5.Common;

type
  THbfixCase = record
    Name, Fix, Target, Verdict: string;
    WantExit: Integer;
    Writer: string;
    UseList: TArray<string>;
    Opts: string;
    Args: TArray<string>;
    HasTimed, TimedOut: Boolean;
  end;

function Mk(const pName, pFix, pTarget, pVerdict: string; pExit: Integer; const pUses: array of string; const pOpts: string = ''; const pWriter: string = ''): THbfixCase;  // dl:ok too-many-parameters@a0af -- REVIEWED 2026-12-07 DTEST4A: private builder of one twin case record, parameters mirror the runner case fields
begin
  Result:= Default(THbfixCase);
  Result.Name:= pName;
  Result.Fix:= pFix;
  Result.Target:= pTarget;
  Result.Verdict:= pVerdict;
  Result.WantExit:= pExit;
  Result.Writer:= pWriter;
  Result.Opts:= pOpts;
  for var U: string in pUses do
    Result.UseList:= Result.UseList + [U];
end;

function Cases: TArray<THbfixCase>;
begin
  Result:= [
    Mk('H1 outside property write is a writer', 'fields-property', 'fpProps.TItem.FNumber', 'MAY-BE-UNSET', 1, ['fpProps.pas#USE-ITEM=MAY-BE-UNSET|*no-declared-ctor*',
      'FieldsProperty.dpr#USE-ITEM-PROP=MAY-BE-UNSET|*no-declared-ctor*receiver-unproven*', 'FieldsProperty.dpr#USE-ITEM-FMT=MAY-BE-UNSET|*no-declared-ctor*receiver-unproven*'],
      '', 'FieldsProperty.dpr#Item.Number:= 5'),
    Mk('H1 Self property write in ctor SET', 'fields-property', 'fpProps.TSelfProp.FNumber', 'SET', 0, ['fpProps.pas#USE-SELFPROP=SET|'], '', 'fpProps.pas#  Number:= 1;'),
    Mk('H1 twin setter always SET', 'fields-property', 'fpProps.TSelfSet.FName', 'SET', 0, ['fpProps.pas#USE-SELFSET=SET|']),
    Mk('H1 twin setter conditional MAY', 'fields-property', 'fpProps.TCondSet.FName', 'MAY-BE-UNSET', 1, ['fpProps.pas#USE-CONDSET=MAY-BE-UNSET|*ctor-misses-field*']),
    Mk('H1 twin setter outside MAY', 'fields-property', 'fpProps.TNamed.FName', 'MAY-BE-UNSET', 1, ['fpProps.pas#USE-NAMED=MAY-BE-UNSET|*no-declared-ctor*']),
    Mk('H1 twin property never written', 'fields-property', 'fpProps.TUnwritten.FNever', 'NEVER-SET', 1, ['fpProps.pas#USE-UNWRITTEN=NEVER-SET|']),
    Mk('H1 twin read-only property', 'fields-property', 'fpProps.TReadOnly.FRo', 'NEVER-SET', 1, ['fpProps.pas#USE-READONLY=NEVER-SET|', 'fpProps.pas#USE-READONLY-PROP=NEVER-SET|']),
    Mk('H1 property write on a dictionary value', 'fields-property', 'fpProps.TSideHolder.FSide', 'MAY-BE-UNSET', 1, ['fpProps.pas#USE-SIDE=MAY-BE-UNSET|*no-declared-ctor*'], '', 'FieldsProperty.dpr#B.Side:= ''x'''),
    Mk('same-method write; foreign read MAY', 'fields-samewrite', 'fsRun.TRun.FSecs', 'MAY-BE-UNSET', 1, ['fsRun.pas#USE-SAME=SET|', 'fsRun.pas#USE-PEEK=MAY-BE-UNSET|*ctor-misses-field*',
      'fsRun.pas#USE-COND=MAY-BE-UNSET|*ctor-misses-field*', 'fsRun.pas#USE-OTHER=MAY-BE-UNSET|*receiver-unproven*']),
    Mk('F5 unit var never read', 'fields-samewrite', 'fsRun.GUnread', 'SET', 0, [], 'Limit=no-judged-use~Summary=*no judged use*'),
    Mk('H2 streamed component SET', 'fields-dfm', 'fdForm.TDfmForm.edtName', 'SET', 0, ['fdForm.pas#USE-EDT=SET|'], 'NoLimit=no-judged-use'),
    Mk('H2 streamed, never read', 'fields-dfm', 'fdForm.TDfmForm.lblIdle', 'SET', 0, [], 'Limit=no-judged-use~Summary=*no judged use*'),
    Mk('H2 twin not streamed MAY', 'fields-dfm', 'fdForm.TDfmForm.FCount', 'MAY-BE-UNSET', 1, ['fdForm.pas#USE-COUNT=MAY-BE-UNSET|*no-declared-ctor*']),
    Mk('H3 cap ran out -> MAY budget', 'fields-property', 'fpProps.TSelfSet.FName', 'MAY-BE-UNSET', 1, ['fpProps.pas#USE-SELFSET=MAY-BE-UNSET|*budget*'], 'Limit=stopped-after *~Summary=*stopped after*'),
    Mk('H3 no cap (0) stays SET', 'fields-property', 'fpProps.TSelfSet.FName', 'SET', 0, ['fpProps.pas#USE-SELFSET=SET|'], 'NoLimit=stopped-after *'),
    Mk('H1 unresolved receiver property write', 'fields-property', 'fpProps.TLooseHolder.FLoose', 'MAY-BE-UNSET', 1, ['fpProps.pas#USE-LOOSE=MAY-BE-UNSET|*soft-writer*'])];
  Result[13].Args:= ['--max-seconds', '0.0001'];
  Result[13].HasTimed:= True;
  Result[13].TimedOut:= True;
  Result[14].Args:= ['--max-seconds', '0'];
  Result[14].HasTimed:= True;
  Result[14].TimedOut:= False;
end;

function CheckIds: TArray<string>;
begin
  Result:= ['index fields-dfm (exit 0)', 'index fields-property (exit 0)', 'index fields-samewrite (exit 0)'];
  for var C: THbfixCase in Cases do
    Result:= Result + [C.Name + ': ' + C.Target, C.Name + ': exit ' + IntToStr(C.WantExit)];
  Result:= Result + ['H3 --max-seconds abc is a usage error', 'H3 --max-seconds -1 is a usage error', 'H3 --help lists --max-seconds on the check-init line',
    'comparator control: a flipped verdict is reported'];
end;

// The case as the shared engine wants it (the uses get an unasserted witness part).
function AsHb(const pC: THbfixCase): TDLHbCase;
begin
  var U: TArray<string>:= nil;
  for var S: string in pC.UseList do
    U:= U + [S + '|*'];
  Result:= TDLHb.Mk(pC.Name, pC.Fix, pC.Target, pC.Verdict, pC.WantExit, U, pC.Opts);
end;

// Line of the single source line of a file holding a text; -1 when not exactly one.
function SingleLine(const pDir, pSpec: string): Integer;
begin
  Result:= -1;
  var P: Integer:= pSpec.IndexOf('#');
  var Ls: TArray<string>:= TFile.ReadAllLines(TPath.Combine(pDir, pSpec.Substring(0, P)));
  var Text: string:= pSpec.Substring(P + 1);
  var N: Integer:= 0;
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].ToLower.Contains(Text.ToLower) then
    begin
      Inc(N);
      Result:= I + 1;
    end;
  if N <> 1 then
    Result:= -1;
end;

// Mismatches of one case against its parsed answer: the shared comparison plus the runner's writer and budget checks.
function CompareCase(const pC: THbfixCase; const pHb: TDLHbCase; pAns: TJSONValue; const pDir: string): TArray<string>;
var
  Obj: TJSONObject;
begin
  Obj:= nil;
  if pAns is TJSONObject then
    Obj:= TJSONObject(pAns)
  else if (pAns is TJSONArray) and (TJSONArray(pAns).Count > 0) and (TJSONArray(pAns).Items[0] is TJSONObject) then
    Obj:= TJSONObject(TJSONArray(pAns).Items[0]);
  var Opts: TDLHbOpts:= Default(TDLHbOpts);
  Opts.StrictMarker:= True;
  Result:= TDLHb.Compare(pHb, Obj, pDir, Opts);
  if Obj = nil then
    Exit;
  if pC.HasTimed then
  begin
    var B: TJSONValue:= Obj.GetValue('budget');
    var Got: Boolean:= (B is TJSONObject) and TJSONObject(B).GetValue<Boolean>('timed_out', False);
    if Got <> pC.TimedOut then
      Result:= Result + ['budget.timed_out expected ' + BoolToStr(pC.TimedOut, True) + ' got ' + BoolToStr(Got, True)];
    if pC.TimedOut and not ((B is TJSONObject) and TJSONObject(B).GetValue<Boolean>('exhausted', False)) then
      Result:= Result + ['budget.exhausted is false on a timed-out answer'];
  end;
  if pC.Writer <> '' then
  begin
    var Line: Integer:= SingleLine(pDir, pC.Writer);
    var Hits: Integer:= 0;
    var Ws: TJSONValue:= Obj.GetValue('writers');
    if Ws is TJSONArray then
      for var W: TJSONValue in TJSONArray(Ws) do
        if (W is TJSONObject) and SameText(TPath.GetFileName(TJSONObject(W).GetValue<string>('file', '')), pC.Writer.Substring(0, pC.Writer.IndexOf('#'))) and
          (TJSONObject(W).GetValue<Integer>('line', 0) = Line) and TJSONObject(W).GetValue<Boolean>('counts', False) then
          Inc(Hits);
    if Hits <> 1 then
      Result:= Result + ['writer ' + pC.Writer + ' (line ' + IntToStr(Line) + '): ' + IntToStr(Hits) + ' counting writer rows'];
  end;
end;

procedure TDLT4as5V152HbfixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5hbfix');
  var Dbs: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var First: TJSONValue:= nil;
  var FirstCase: THbfixCase;
  try
    var All: TArray<THbfixCase>:= Cases;
    var Fixes: TArray<string>:= ['fields-dfm', 'fields-property', 'fields-samewrite'];
    for var Fix: string in Fixes do
    begin
      Fx.CopyFixture('tests\fixtures\happens-before\' + Fix, 'fx\' + Fix);
      var Db: string:= Fx.P(Fix + '.sqlite');
      var R: TDLProcResult:= TT45.Go(Fx, ['index', Fx.P('fx\' + Fix), '--db', Db]);
      FRec.Add('index ' + Fix + ' (exit 0)', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
      Dbs.Add(Fix, Db);
    end;
    for var C: THbfixCase in All do
    begin
      var A: TArray<string>:= ['check-init', C.Target, '--db', Dbs[C.Fix], '--json'];
      for var X: string in C.Args do
        A:= A + [X];
      var R: TDLProcResult:= TT45.Go(Fx, A);
      var J: TJSONValue:= TT45.Json(R.StdOut.Trim);
      var Dir: string:= Fx.P('fx\' + C.Fix);
      var Mis: TArray<string>:= CompareCase(C, AsHb(C), J, Dir);
      var Detail: string:= 'mismatches=' + IntToStr(Length(Mis)) + (if Length(Mis) > 0 then ' ' + string.Join(' ;; ', Mis) else '');
      FRec.Add(C.Name + ': ' + C.Target, Length(Mis) = 0, Detail);
      FRec.Add(C.Name + ': exit ' + IntToStr(C.WantExit), R.ExitCode = C.WantExit, 'exit=' + IntToStr(R.ExitCode));
      if First = nil then
      begin
        First:= J;
        FirstCase:= C;
      end
      else
        J.Free;
    end;
    for var Bad: string in ['abc', '-1'] do
    begin
      var R: TDLProcResult:= TT45.Go(Fx, ['check-init', 'fpProps.TSelfSet.FName', '--db', Dbs['fields-property'], '--json', '--max-seconds', Bad]);
      FRec.Add('H3 --max-seconds ' + Bad + ' is a usage error', (R.ExitCode = 2) and (R.StdOut.Trim = ''), 'exit=' + IntToStr(R.ExitCode));
    end;
    var Help: string:= TT45.Go(Fx, ['--help']).Both;
    var Lines: Integer:= 0;
    var Ok: Integer:= 0;
    for var L: string in Help.Replace(#13, '').Split([#10]) do
      if TT45.Rx(L, 'check-init') and TT45.Rx(L, '--max-routines') then
      begin
        Inc(Lines);
        if TT45.Rx(L, '--max-seconds') then
          Inc(Ok);
      end;
    FRec.Add('H3 --help lists --max-seconds on the check-init line', Ok >= 1, 'lines=' + IntToStr(Lines));
    var Flip: THbfixCase:= FirstCase;
    Flip.Verdict:= (if FirstCase.Verdict = 'SET' then 'MAY-BE-UNSET' else 'SET');
    var Fm: TArray<string>:= CompareCase(Flip, AsHb(Flip), First, Fx.P('fx\' + FirstCase.Fix));
    FRec.Add('comparator control: a flipped verdict is reported', Length(Fm) >= 1, 'mismatches=' + IntToStr(Length(Fm)));
  finally
    First.Free;
    Dbs.Free;
    Fx.Free;
  end;
end;

procedure TDLT4as5V152HbfixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V152HbfixTest.T5HbfixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5HbfixCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4as5V152HbfixTest);

end.
