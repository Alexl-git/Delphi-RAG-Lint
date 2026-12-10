unit DLT.Fp168.FlowFp;

/// <summary>FP168-FLOW: the false-positive shapes of four flow rules, each with a positive control that the rule still fires on a true case. Fixture tests\lint\fp168-flow (four units, one scratch index).</summary>
/// <remarks>
/// <para>used-before-assignment (ORM3S-11): a static array filled in a for loop bounded by High() of a UNIT-level
/// constant array of the same range, and a case over a unit enum covering every member with no else, are silent;
/// an unfilled array, a scalar, a case missing a member / with a skipping arm / a range label / an enum with
/// explicit ordinals, a loop over another range and a loop over a shadowing dynamic array still fire.</para>
/// <para>overwrite-before-read (ORM3S-13): a store overwritten on only SOME paths is silent; one overwritten on
/// every path (if/else, nested both arms, plain, case with else) fires.</para>
/// <para>index-possibly-out-of-range (FP151-6): over-allocation, count invariant and the Exit cap give no warning;
/// a map lookup is a hint only; the foreign-array read and a one-past-the-end read are warnings.</para>
/// <para>indexof-result-unchecked (G-63): an IndexOf result kept in a variable and used unchecked fires; a checked
/// one (if / Exit guard) is silent.</para>
/// <para>Findings are mapped to routines by the last `procedure` / `function` header above each line. Category fp168.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>FP168-FLOW flow-rule false positives and their positive controls.</summary>
  [TestFixture]
  [Category('fp168')]
  TDLTFp168FlowFpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Fp168FlowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

const
  CUba = 'used-before-assignment';
  CObr = 'overwrite-before-read';
  CIdx = 'index-possibly-out-of-range';
  CIof = 'indexof-result-unchecked';

  CUbaSilent: array[0..5] of string = ('LoopFillSilent', 'LoopFillBlockSilent', 'LoopFillNestedReadSilent',
    'EnumCaseFullSilent', 'EnumCaseRaiseArmSilent', 'EnumCaseScopedExitSilent');
  CUbaFire: array[0..7] of string = ('NeverFilledFire', 'ScalarFire', 'EnumCaseMissingFire', 'EnumCaseArmSkipsFire',
    'EnumCaseRangeFire', 'EnumCaseGapFire', 'LoopFillOtherRangeFire', 'LoopFillShadowFire');
  CObrSilent: array[0..7] of string = ('DefaultThenIfSilent', 'DefaultThenIfBlockSilent', 'DefaultThenCaseSilent',
    'DefaultThenNestedIfSilent', 'DefaultThenWhileSilent', 'DefaultThenForSilent', 'DefaultThenEarlyReadSilent',
    'DefaultThenTrySilent');
  CObrFire: array[0..3] of string = ('DefaultThenNestedBothFire', 'DefaultThenIfElseFire', 'DefaultThenPlainFire',
    'DefaultThenCaseElseFire');
  CIdxSilent: array[0..2] of string = ('OverAllocSilent', 'CountInvariantSilent', 'ExitCapSilent');
  CIdxFire: array[0..1] of string = ('MissedForeignFire', 'OverReadFire');
  CIofSilent: array[0..1] of string = ('KeptCheckedSilent', 'KeptExitGuardSilent');
  CIofFire: array[0..1] of string = ('KeptThenDeleteFire', 'KeptThenSubscriptFire');

/// <summary>Per routine of one fixture unit: the severities of one rule's findings, as "sev;sev;".</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The scratch index.</param>
/// <param name="pUnit">The fixture unit file name.</param>
/// <param name="pRule">The rule id.</param>
/// <returns>Routine name to severities; the caller frees it.</returns>
function SevByRoutine(pFx: TC4Fx; const pDb, pUnit, pRule: string): TDictionary<string, string>;
begin
  var Src: string:= pFx.P(pUnit);
  var Found: TArray<TTwinFind>:= TT3.Finds(pFx, ['lint', Src, '--db', pDb, '--rule', pRule]);
  var Lines: TArray<string>:= TFile.ReadAllLines(Src);
  var Owner: TArray<string>:= nil;
  SetLength(Owner, Length(Lines) + 1);
  var Cur: string:= '';
  for var I: Integer:= 0 to High(Lines) do
  begin
    var M: TMatch:= TRegEx.Match(Lines[I], '^(procedure|function)\s+([\w.]+)');
    if M.Success then
      Cur:= M.Groups[2].Value;
    Owner[I + 1]:= Cur;
  end;
  Result:= TDictionary<string, string>.Create;
  for var F: TTwinFind in Found do
    if (F.Rule = pRule) and (F.Line >= 1) and (F.Line <= High(Owner)) then
    begin
      var Old: string;
      if not Result.TryGetValue(Owner[F.Line], Old) then
        Old:= '';
      Result.AddOrSetValue(Owner[F.Line], Old + LowerCase(F.Severity) + ';');
    end;
end;

/// <summary>Records "silent in X" / "fires in X" for one rule's routine lists.</summary>
/// <param name="pRec">The recorder.</param>
/// <param name="pTag">Rule tag used in the check ids.</param>
/// <param name="pBy">Routine to severities.</param>
/// <param name="pSilent">Routines with no finding at all (an empty severity filter) or no WARNING (pWarnOnly).</param>
/// <param name="pFire">Routines that must have a warning or error.</param>
/// <param name="pWarnOnly">True: a hint in a silent routine is allowed.</param>
procedure RecordRule(pRec: TC4Rec; const pTag: string; pBy: TDictionary<string, string>;
  const pSilent, pFire: array of string; pWarnOnly: Boolean);
begin
  for var S: string in pSilent do
  begin
    var Sev: string;
    if not pBy.TryGetValue(S, Sev) then
      Sev:= '';
    var Ok: Boolean:= if pWarnOnly then not (Sev.Contains('warning') or Sev.Contains('error')) else Sev = '';
    pRec.Add(pTag + ': silent in ' + S, Ok, 'reported: ' + Sev);
  end;
  for var S: string in pFire do
  begin
    var Sev: string;
    if not pBy.TryGetValue(S, Sev) then
      Sev:= '';
    pRec.Add(pTag + ': fires in ' + S, Sev.Contains('warning') or Sev.Contains('error'), 'not reported: ' + Sev);
  end;
end;

procedure TDLTFp168FlowFpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('fp168flow');
  try
    Fx.CopyFixture('tests\lint\fp168-flow');
    Fx.Put('drag-lint.json', '{}');
    var Db: string:= Fx.P('fp168.sqlite');
    TT46.Ix(Fx, Fx.Work, Db);
    var By: TDictionary<string, string>:= SevByRoutine(Fx, Db, 'Fp168Uba.pas', CUba);
    try
      RecordRule(FRec, 'uba', By, CUbaSilent, CUbaFire, False);
    finally
      By.Free;
    end;
    By:= SevByRoutine(Fx, Db, 'Fp168Obr.pas', CObr);
    try
      RecordRule(FRec, 'obr', By, CObrSilent, CObrFire, False);
    finally
      By.Free;
    end;
    By:= SevByRoutine(Fx, Db, 'Fp168Idx.pas', CIdx);
    try
      RecordRule(FRec, 'idx', By, CIdxSilent, CIdxFire, True);
      var Sev: string;
      if not By.TryGetValue('MapDomainHint', Sev) then
        Sev:= '';
      FRec.Add('idx: hint only in MapDomainHint', Sev = 'hint;', 'severities: ' + Sev);
    finally
      By.Free;
    end;
    By:= SevByRoutine(Fx, Db, 'Fp168IndexOf.pas', CIof);
    try
      RecordRule(FRec, 'iof', By, CIofSilent, CIofFire, False);
    finally
      By.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTFp168FlowFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTFp168FlowFpTest.T1Fp168FlowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids, in the order SetupFixture records them.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
var
  L: TList<string>;

  procedure AddRule(const pTag: string; const pSilent, pFire: array of string);
  begin
    for var S: string in pSilent do
      L.Add(pTag + ': silent in ' + S);
    for var S: string in pFire do
      L.Add(pTag + ': fires in ' + S);
  end;

begin
  L:= TList<string>.Create;
  try
    AddRule('uba', CUbaSilent, CUbaFire);
    AddRule('obr', CObrSilent, CObrFire);
    AddRule('idx', CIdxSilent, CIdxFire);
    L.Add('idx: hint only in MapDomainHint');
    AddRule('iof', CIofSilent, CIofFire);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

initialization
  TC4Registry.Add('T1Fp168FlowCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTFp168FlowFpTest);

end.