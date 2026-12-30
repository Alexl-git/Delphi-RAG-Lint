unit DLT.V314effects.Answers;

/// <summary>2.14 EFFECTS314. Rules and refactorings ask one place what a call or a property changes: yes, no or not known.</summary>
/// <remarks>RED on the engine before: chain_getter, twice_getter, range_getter (reported although the getter counts up),
/// chain_virtual_says (reported as certain), circuit_all, circuit_interface, circuit_object_virtual, assert_all, query_virtual (silent although
/// each known implementation changes a field), drop_getter, drop_bare, drop_virtual, swap_getter (planned: the change was lost or moved), defer_known (planned), defer_unknown_named.
/// The other checks are the positive controls and hold on both engines. Category v314effects.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One fixture unit, indexed once; five rules and the plans of change-signature.</summary>
  [TestFixture]
  [Category('v314effects')]
  TDLTV314effectsAnswersTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FLines: TArray<string>;
    procedure CheckRule(const pRule: string; const pReported, pSilent: array of string);
    procedure CheckPlan(const pId, pRoutine: string; const pChange: array of string; const pRefusal: string);
    procedure CheckDefer;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V314effectsAnswersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs5.Common;

const
  AREA = 'v314effects';
  FIXTURE = 'tests\dltester\areas\v314effects\fixture\app';
  APP = 'app';
  USE_UNIT = 'EfUse.pas';
  NONE = 'none';
  CHANGES = 'changes something';
  UNKNOWN = 'not known';
  DROP: array[0..1] of string = ('--remove', 'B');
  SWAP: array[0..1] of string = ('--order', 'B,A');

{ One check per mark: pRule reports the line that ends in it, or does not. A mark that is not in the fixture is red. }
procedure TDLTV314effectsAnswersTest.CheckRule(const pRule: string; const pReported, pSilent: array of string);
begin
  var Hits: string:= ',';
  for var Finding: TTwinFind in TT3.Finds(FFx, ['lint-all', '--db', FFx.Db, '--library-db', NONE, '--rule', pRule]) do
    if SameText(Finding.Rule, pRule) and SameText(Finding.FileName, USE_UNIT) then
    begin
      Hits:= Hits + IntToStr(Finding.Line) + ',';
      if ContainsText(FLines[Finding.Line - 1], '// chain_virtual') then
        FRec.Add('chain_virtual_says', ContainsText(Finding.Msg, UNKNOWN), Finding.Msg);
      if ContainsText(FLines[Finding.Line - 1], '// chain_field') then
        FRec.Add('chain_field_says', not ContainsText(Finding.Msg, UNKNOWN), Finding.Msg);
    end;
  for var I: Integer:= 0 to High(FLines) do
  begin
    var At: Integer:= Pos('// ', FLines[I]);
    if At = 0 then Continue;
    var Mark: string:= Copy(FLines[I], At + Length('// '), MaxInt);
    var IsHit: Boolean:= Hits.Contains(',' + IntToStr(I + 1) + ',');
    if MatchStr(Mark, pReported) then FRec.Add(Mark, IsHit, Format('line %d, hits %s', [I + 1, Hits]));
    if MatchStr(Mark, pSilent) then FRec.Add(Mark, not IsHit, Format('line %d, hits %s', [I + 1, Hits]));
  end;
end;

{ pRefusal = '': the change is planned; else it is refused with this text. }
procedure TDLTV314effectsAnswersTest.CheckPlan(const pId, pRoutine: string; const pChange: array of string; const pRefusal: string);
begin
  var Res: TC4Res:= FFx.Run(['change-signature', '--name', 'EfUse.' + pRoutine, pChange[0], pChange[1], '--db', FFx.Db, '--library-db', NONE, '--plan']);
  var IsRefused: Boolean:= ContainsText(Res.Out, 'REFUSED (argument-has-call)');
  FRec.Add(pId, if pRefusal = '' then (Res.Code = 0) and not IsRefused else IsRefused and ContainsText(Res.Out, pRefusal), Res.Out);
end;

{ lazy-init --defer: a known change elsewhere refuses with its place; a call nobody knows is named, and the work on the own object is not. }
procedure TDLTV314effectsAnswersTest.CheckDefer;
begin
  var Known: TC4Res:= FFx.Run(['lazy-init', '--unit', 'EfInitKnown', '--plan', '--defer', '--db', FFx.Db, '--library-db', NONE]);
  FRec.Add('defer_known', ContainsText(Known.Out, 'effect-elsewhere') and ContainsText(Known.Out, 'EfInitKnown.pas:23') and ContainsText(Known.Out, 'RegisterName'), Known.Out);
  var Unknown: TC4Res:= FFx.Run(['lazy-init', '--unit', 'EfInitUnknown', '--plan', '--defer', '--db', FFx.Db, '--library-db', NONE]);
  FRec.Add('defer_unknown_planned', (Unknown.Code = 0) and not ContainsText(Unknown.Out, 'refused'), Unknown.Out);
  FRec.Add('defer_unknown_named', ContainsText(Unknown.Out, 'check line 23  RegisterThing'), Unknown.Out);
  FRec.Add('defer_own_silent', ContainsText(Unknown.Out, 'entry point') and not ContainsText(Unknown.Out, 'GUnknown.Add: not known'), Unknown.Out);
end;

procedure TDLTV314effectsAnswersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create(AREA);
  try
    FFx.CopyFixture(FIXTURE, APP);
    FLines:= FFx.Text(APP + '\' + USE_UNIT).Replace(#13, '').Split([#10]);
    S5Go(FFx, FFx.Work, ['index', FFx.P(APP), '--deep', '--db', FFx.Db, '--library-db', NONE]);
    CheckRule('repeated-else-if-condition', ['chain_field', 'chain_cache', 'chain_virtual'], ['chain_getter']);
    CheckRule('duplicate-logical-operand', ['twice_field'], ['twice_getter']);
    CheckRule('manual-inrange', ['range_field'], ['range_getter']);
    CheckRule('side-effect-in-short-circuit', ['circuit_all', 'circuit_interface', 'circuit_object', 'circuit_object_virtual'], ['circuit_some', 'circuit_plain']);
    CheckRule('assert-with-side-effect', ['assert_all', 'assert_object'], ['assert_some', 'assert_plain', 'assert_first_use']);
    CheckRule('query-name-with-effect', ['query_object', 'query_virtual', 'query_lock_open'], ['query_plain', 'query_lock']);
    CheckPlan('drop_getter', 'DropTick', DROP, CHANGES);
    CheckPlan('drop_bare', 'DropBare', DROP, CHANGES);
    CheckPlan('drop_virtual', 'DropMix', DROP, UNKNOWN);
    CheckPlan('drop_field', 'DropValue', DROP, '');
    CheckPlan('drop_plain', 'DropPlain', DROP, '');
    CheckPlan('drop_local', 'DropLocal', DROP, '');
    CheckPlan('swap_getter', 'SwapTick', SWAP, CHANGES);
    CheckPlan('swap_constant', 'SwapConst', SWAP, '');
    CheckPlan('swap_field', 'SwapValue', SWAP, '');
    CheckDefer;
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLTV314effectsAnswersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV314effectsAnswersTest.V314effectsAnswersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V314effectsAnswersCheck', ['chain_getter', 'chain_field', 'chain_field_says', 'chain_cache', 'chain_virtual', 'chain_virtual_says',
    'twice_getter', 'twice_field', 'range_getter', 'range_field', 'circuit_all', 'circuit_some', 'circuit_interface', 'circuit_object',
    'circuit_object_virtual', 'circuit_plain', 'assert_all', 'assert_some', 'assert_object', 'assert_plain', 'assert_first_use', 'query_object', 'query_virtual', 'query_plain', 'query_lock', 'query_lock_open',
    'drop_getter', 'drop_bare', 'drop_virtual', 'drop_field', 'drop_plain', 'drop_local', 'swap_getter', 'swap_constant', 'swap_field',
    'defer_known', 'defer_unknown_planned', 'defer_unknown_named', 'defer_own_silent']);
  TDUnitX.RegisterTestFixture(TDLTV314effectsAnswersTest);

end.
