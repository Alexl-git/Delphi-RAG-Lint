unit DLT.V260puritycache26.CacheShapes;

/// <summary>2.6 PURITYCACHE26: three cache fills PURITYMEMO25 left scored 's' / 'g'. (1) a probe asked again until the
/// answer is yes, `if FHas &lt;&gt; 1 then FHas:= if Probe then 1 else 0`; (2) the `= 0` sentinel, `if FIdx = 0 then
/// begin FIdx:= 2; .. FIdx:= 1; end`; (3) the early-exit lazy creation, `if FX &lt;&gt; nil then Exit(FX); FX:=
/// TX.Create`. Each is a memo only in a function without parameters that returns the variable. Positive controls keep
/// their effect: a second write beside the fill, a latch that stores one fixed number, a value taken from a
/// parameter, a countdown, the guard of another variable, a variable read for anything but the answer, two guards, a
/// step from the old value, a procedure; and for the creation another field or object, an existing object, a variable
/// cleared again, a parameter, a loop, a creation before the guard, the inverted guard and a guard in a nested
/// routine.</summary>
/// <remarks>Category v260puritycache26; runner DLT.V260purityfileage26.PurityFixture.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The cache-shape purity exemptions, with positive controls.</summary>
  [TestFixture]
  [Category('v260puritycache26')]
  TDLTV260puritycache26CacheShapesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, reads the summaries and runs both rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260puritycache26Check(const pId: string);
  end;

implementation

uses
  DLT.V260purityfileage26.PurityFixture;

const
  { The fixture unit, one source line per element. }
  CT_SRC: TArray<string> = [
    'unit CsFx;',
    'interface',
    'type',
    '  TBag = class',
    '  public',
    '    FN: Integer;',
    '    procedure Add(N: Integer);',
    '  end;',
    '  THost = class',
    '  private',
    '    FRetry, FZero, FNum, FLatch, FLatchR, FParam, FCount, FOther, FRead, FTwice, FSelfR, FHits, FPlain, FNoAns: Integer;',
    '    FBag, FBagA, FBagHit, FBagOther, FBagSet, FBagTwice, FBagArg, FBagLoop, FBagLate, FBagNil, FBagNest: TBag;',
    '    FAny: TBag;',
    '  public',
    '    function Retry: Boolean;',
    '    function Zero: Boolean;',
    '    function PlainRead: Integer;',
    '    function RetryHit: Boolean;',
    '    function Latch: Boolean;',
    '    function LatchRetry: Boolean;',
    '    function FromParam(M: Integer): Boolean;',
    '    function Countdown: Boolean;',
    '    function OtherGuard: Boolean;',
    '    function ReadsOn: Boolean;',
    '    function Twice: Boolean;',
    '    function SelfRead: Boolean;',
    '    procedure NoAnswer;',
    '    function Bag: TBag;',
    '    function BagAssigned: TBag;',
    '    function BagHit: TBag;',
    '    function BagOther: TBag;',
    '    function BagSet: TBag;',
    '    function BagTwice: TBag;',
    '    function BagArg(N: Integer): TBag;',
    '    function BagLoop: TBag;',
    '    function BagLate: TBag;',
    '    function BagNil: TBag;',
    '    function BagNest: TBag;',
    '    function WRetry(var K: Integer): Boolean;',
    '    function WZero(var K: Integer): Boolean;',
    '    function WBag(var K: Integer): Boolean;',
    '    function WLatch(var K: Integer): Boolean;',
    '    function WBagOther(var K: Integer): Boolean;',
    '    procedure Run(Ok: Boolean);',
    '  end;',
    'function Reg: TBag;',
    'function RegHit: TBag;',
    'implementation',
    'var',
    '  GReg, GRegHit: TBag;',
    '  GHits: Integer;',
    'function Probe: Boolean;',
    'begin',
    '  Result:= True;',
    'end;',
    'procedure TBag.Add(N: Integer);',
    'begin',
    '  FN:= FN + N;',
    'end;',
    'function THost.Retry: Boolean;',
    'begin',
    '  if FRetry <> 1 then FRetry:= if Probe then 1 else 0;',
    '  Result:= FRetry = 1;',
    'end;',
    'function THost.Zero: Boolean;',
    '{ asked once: 2 = absent }',
    'begin',
    '  if FZero = 0 then',
    '  begin',
    '    FZero:= 2;',
    '    if Probe then FZero:= 1;',
    '  end;',
    '  Result:= FZero = 1;',
    'end;',
    'function THost.PlainRead: Integer;',
    'begin',
    '  if Self.FPlain = 0 then FPlain:= Ord(Probe) + 1;',
    '  Result:= Self.FPlain;',
    'end;',
    'function THost.RetryHit: Boolean;',
    'begin',
    '  if FNum <> 1 then',
    '  begin',
    '    FNum:= if Probe then 1 else 0;',
    '    FHits:= FHits + 1;',
    '  end;',
    '  Result:= FNum = 1;',
    'end;',
    'function THost.Latch: Boolean;',
    'begin',
    '  if FLatch = 0 then FLatch:= 1;',
    '  Result:= FLatch = 1;',
    'end;',
    'function THost.LatchRetry: Boolean;',
    'begin',
    '  if FLatchR <> 1 then FLatchR:= 1;',
    '  Result:= FLatchR = 1;',
    'end;',
    'function THost.FromParam(M: Integer): Boolean;',
    'begin',
    '  if FParam <> 1 then FParam:= M + 1;',
    '  Result:= FParam = 1;',
    'end;',
    'function THost.Countdown: Boolean;',
    'begin',
    '  if FCount = 0 then FCount:= Ord(Probe) + 3;',
    '  FCount:= FCount - 1;',
    '  Result:= FCount = 1;',
    'end;',
    'function THost.OtherGuard: Boolean;',
    'begin',
    '  if FRetry <> 1 then FOther:= Ord(Probe);',
    '  Result:= FOther = 1;',
    'end;',
    'function THost.ReadsOn: Boolean;',
    'begin',
    '  if FRead = 0 then FRead:= Ord(Probe) + 1;',
    '  Result:= Odd(FRead);',
    'end;',
    'function THost.Twice: Boolean;',
    'begin',
    '  if FTwice = 0 then FTwice:= Ord(Probe);',
    '  if FTwice = 0 then FTwice:= 2;',
    '  Result:= FTwice = 1;',
    'end;',
    'function THost.SelfRead: Boolean;',
    'begin',
    '  if FSelfR <> 9 then FSelfR:= FSelfR + 1;',
    '  Result:= FSelfR = 9;',
    'end;',
    'procedure THost.NoAnswer;',
    'begin',
    '  if FNoAns = 0 then FNoAns:= Ord(Probe) + 1;',
    'end;',
    'function THost.Bag: TBag;',
    'begin',
    '  if FBag <> nil then Exit(FBag);',
    '  FBag:= TBag.Create;',
    '  Result:= FBag;',
    '  if not Probe then Exit;',
    '  FBag.Add(3);',
    'end;',
    'function THost.BagAssigned: TBag;',
    'begin',
    '  if Assigned(FBagA) then Exit(FBagA);',
    '  FBagA:= TBag.Create;',
    '  Result:= FBagA;',
    'end;',
    'function THost.BagHit: TBag;',
    'begin',
    '  if FBagHit <> nil then Exit(FBagHit);',
    '  FBagHit:= TBag.Create;',
    '  FHits:= FHits + 1;',
    '  Result:= FBagHit;',
    'end;',
    'function THost.BagOther: TBag;',
    'begin',
    '  if FBagOther <> nil then Exit(FBagOther);',
    '  FBagOther:= TBag.Create;',
    '  FAny.Add(1);',
    '  Result:= FBagOther;',
    'end;',
    'function THost.BagSet: TBag;',
    'begin',
    '  if FBagSet <> nil then Exit(FBagSet);',
    '  FBagSet:= FAny;',
    '  Result:= FBagSet;',
    'end;',
    'function THost.BagTwice: TBag;',
    'begin',
    '  if FBagTwice <> nil then Exit(FBagTwice);',
    '  FBagTwice:= TBag.Create;',
    '  Result:= FBagTwice;',
    '  FBagTwice:= nil;',
    'end;',
    'function THost.BagArg(N: Integer): TBag;',
    'begin',
    '  if FBagArg <> nil then Exit(FBagArg);',
    '  FBagArg:= TBag.Create;',
    '  FBagArg.Add(N);',
    '  Result:= FBagArg;',
    'end;',
    'function THost.BagLoop: TBag;',
    'begin',
    '  if FBagLoop <> nil then Exit(FBagLoop);',
    '  while Probe do FBagLoop:= TBag.Create;',
    '  Result:= FBagLoop;',
    'end;',
    'function THost.BagLate: TBag;',
    'begin',
    '  FBagLate:= TBag.Create;',
    '  if FBagLate <> nil then Exit(FBagLate);',
    '  Result:= FBagLate;',
    'end;',
    'function THost.BagNil: TBag;',
    'begin',
    '  if FBagNil = nil then Exit(FBagNil);',
    '  FBagNil:= TBag.Create;',
    '  Result:= FBagNil;',
    'end;',
    'function THost.BagNest: TBag;',
    '  function Peek: TBag;',
    '  begin',
    '    if FBagNest <> nil then Exit(FBagNest);',
    '    Result:= nil;',
    '  end;',
    'begin',
    '  Peek;',
    '  FBagNest:= TBag.Create;',
    '  Result:= FBagNest;',
    'end;',
    'function THost.WRetry(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Retry;',
    'end;',
    'function THost.WZero(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Zero;',
    'end;',
    'function THost.WBag(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Bag <> nil;',
    'end;',
    'function THost.WLatch(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Latch;',
    'end;',
    'function THost.WBagOther(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= BagOther <> nil;',
    'end;',
    'procedure THost.Run(Ok: Boolean);',
    'var',
    '  X: Integer;',
    'begin',
    '  X:= 0;',
    '  if Ok and WRetry(X) then X:= 1;',
    '  if Ok and WZero(X) then X:= 2;',
    '  if Ok and WBag(X) then X:= 3;',
    '  if Ok and WLatch(X) then X:= 4;',
    '  if Ok and WBagOther(X) then X:= 5;',
    '  if X > 0 then X:= 0;',
    'end;',
    'function Reg: TBag;',
    'begin',
    '  if GReg <> nil then Exit(GReg);',
    '  GReg:= TBag.Create;',
    '  Result:= GReg;',
    'end;',
    'function RegHit: TBag;',
    'begin',
    '  if GRegHit <> nil then Exit(GRegHit);',
    '  GRegHit:= TBag.Create;',
    '  GHits:= GHits + 1;',
    '  Result:= GRegHit;',
    'end;',
    'end.'];

function Fixture: TPurityFixture;
const
  CSesc = 'side-effect-in-short-circuit';
begin
  Result.Area:= 'v260puritycache26';
  Result.UnitName:= 'CsFx';
  Result.Source:= CT_SRC;
  Result.Sums:= [
    ['sum_retry_probe_no_s', 'Retry', '-s'],
    ['sum_zero_sentinel_no_s', 'Zero', '-s'],
    ['sum_zero_plain_answer_no_s', 'PlainRead', '-s'],
    ['sum_early_exit_no_s', 'Bag', '-s'],
    ['sum_early_exit_assigned_no_s', 'BagAssigned', '-s'],
    ['sum_early_exit_global_no_g', 'Reg', '-g'],
    ['sum_retry_other_write_s', 'RetryHit', '+s'],
    ['sum_latch_zero_s', 'Latch', '+s'],
    ['sum_latch_retry_s', 'LatchRetry', '+s'],
    ['sum_value_from_param_s', 'FromParam', '+s'],
    ['sum_countdown_s', 'Countdown', '+s'],
    ['sum_other_guard_s', 'OtherGuard', '+s'],
    ['sum_read_for_other_use_s', 'ReadsOn', '+s'],
    ['sum_two_guards_s', 'Twice', '+s'],
    ['sum_step_from_old_value_s', 'SelfRead', '+s'],
    ['sum_procedure_s', 'NoAnswer', '+s'],
    ['sum_early_exit_other_field_s', 'BagHit', '+s'],
    ['sum_early_exit_other_object_s', 'BagOther', '+s'],
    ['sum_early_exit_existing_object_s', 'BagSet', '+s'],
    ['sum_early_exit_cleared_s', 'BagTwice', '+s'],
    ['sum_early_exit_param_s', 'BagArg', '+s'],
    ['sum_early_exit_loop_s', 'BagLoop', '+s'],
    ['sum_creation_before_guard_s', 'BagLate', '+s'],
    ['sum_inverted_guard_s', 'BagNil', '+s'],
    ['sum_guard_in_nested_routine_s', 'BagNest', '+s'],
    ['sum_early_exit_global_other_write_g', 'RegHit', '+g']];
  Result.Cases:= [
    ['sesc_retry_probe_silent', CSesc, 'Ok and WRetry(', '0'],
    ['sesc_zero_sentinel_silent', CSesc, 'Ok and WZero(', '0'],
    ['sesc_early_exit_silent', CSesc, 'Ok and WBag(', '0'],
    ['sesc_latch_fires', CSesc, 'Ok and WLatch(', '1'],
    ['sesc_early_exit_other_object_fires', CSesc, 'Ok and WBagOther(', '1']];
end;

procedure TDLTV260puritycache26CacheShapesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunPurityFixture(FRec, Fixture);
end;

procedure TDLTV260puritycache26CacheShapesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260puritycache26CacheShapesTest.V260puritycache26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260puritycache26Check', PurityFixtureIds(Fixture));
  TDUnitX.RegisterTestFixture(TDLTV260puritycache26CacheShapesTest);

end.