unit DLT.T4e2.V166R5VariantPunning;

// positive-control: variant-record-punning

/// <summary>Twin of run_v166_R5_variant_punning.ps1 : rule variant-record-punning on tests\fixtures\v166-r5-vrp: one finding per FIRE marker of uVrpPos.pas, none elsewhere, uVrpNeg.pas silent, the rule OFF by default (bug-patterns), lint-all = per-file total; 17 checks -> 17 tests.</summary>
/// <remarks>Port of run_v166_R5_variant_punning.ps1 (PS24-06): the runner's "P line N fires once" checks (one per marker, N read from the fixture) are the nine fixed lines of the frozen fixture here (the test is red when a marker moved); the marker floor is 9 (the fixture lost two markers after the runner's >= 11 was written, the runner is corrected in the same change). Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_R5_variant_punning.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLPs2406V166R5Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Ps2406V166R5Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e2.Common;

const
  RULE = 'variant-record-punning';
  MARKERS = 9;
  FIRE_LINES: array[0..8] of Integer = (69, 77, 99, 111, 119, 121, 129, 148, 154);
  CHECKS: array[0..16] of string = (
    'index exit 0', 'markers read (>= 9)',
    'P line 69 fires once', 'P line 77 fires once', 'P line 99 fires once', 'P line 111 fires once', 'P line 119 fires once',
    'P line 121 fires once', 'P line 129 fires once', 'P line 148 fires once', 'P line 154 fires once',
    'P-extra no unmarked line', 'P-msg names read field, receiver and written field', 'N1 uVrpNeg.pas silent',
    'D1 plain lint reports nothing', 'D2 rules --json: OFF, bug-patterns', 'A1 lint-all = per-file total');

/// <summary>Engine run with stdout only (stderr dropped as the runner does with 2>$null).</summary>
function EngOut(const pArgs: array of string; const pWork: string): string;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork).StdOut;
end;

/// <summary>lint --json is a bare ARRAY of findings with start_line; keeps the rule's findings.</summary>
function Findings(const pArgs: array of string; const pWork: string): TArray<TJSONObject>;
begin
  Result:= [];
  var V: TJSONValue:= TJSONObject.ParseJSONValue(EngOut(pArgs, pWork));
  try
    if V is not TJSONArray then
      Exit;
    for var E: TJSONValue in TJSONArray(V) do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('rule', '') = RULE) then
        Result:= Result + [TJSONObject(E.Clone)];
  finally
    V.Free;
  end;
end;

function LineOf(pObj: TJSONObject): Integer;
begin
  Result:= pObj.GetValue<Integer>('start_line', 0);
end;

procedure FreeAll(const pItems: TArray<TJSONObject>);
begin
  for var O: TJSONObject in pItems do
    O.Free;
end;

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  var Fx: string:= TPath.Combine(pWork, 'fx');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\v166-r5-vrp'), Fx);
  var Db: string:= TPath.Combine(pWork, 'vrp.sqlite');
  var Ix: TDLProcResult:= TT4e2.Eng(['index', Fx, '--db', Db], pWork);
  pSeq.Add(Ix.ExitCode = 0, Ix.StdOut);
  var PosUnit: string:= TPath.Combine(Fx, 'uVrpPos.pas');
  var Neg: string:= TPath.Combine(Fx, 'uVrpNeg.pas');
  var Want: TArray<Integer>:= [];
  var Lines: TArray<string>:= TFile.ReadAllLines(PosUnit);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], '//\s*FIRE\b') then  // dl:ok regex-created-in-loop@67b7 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
      Want:= Want + [I + 1];
  pSeq.Add(Length(Want) >= MARKERS, 'n=' + IntToStr(Length(Want)));
  var P: TArray<TJSONObject>:= Findings(['lint', PosUnit, '--db', Db, '--rule', RULE, '--json'], pWork);
  var N: TArray<TJSONObject>:= Findings(['lint', Neg, '--db', Db, '--rule', RULE, '--json'], pWork);
  var D: TArray<TJSONObject>:= Findings(['lint', PosUnit, '--db', Db, '--json'], pWork);
  var A: TArray<TJSONObject>:= Findings(['lint-all', '--db', Db, '--rule', RULE, '--json'], pWork);
  try
    for var K: Integer:= 0 to MARKERS - 1 do
    begin
      var Cnt: Integer:= 0;
      if K <= High(Want) then
        for var O: TJSONObject in P do
          if LineOf(O) = Want[K] then
            Inc(Cnt);
      pSeq.Add((Cnt = 1) and (K <= High(Want)) and (Want[K] = FIRE_LINES[K]), 'n=' + IntToStr(Cnt) + ' markers=' + IntToStr(Length(Want)));
    end;
    var Extra: string:= '';
    var ExtraN: Integer:= 0;
    for var O: TJSONObject in P do
    begin
      var Known: Boolean:= False;
      for var W: Integer in Want do
        if W = LineOf(O) then
          Known:= True;
      if not Known then
      begin
        Inc(ExtraN);
        Extra:= Extra + IntToStr(LineOf(O)) + ',';  // dl:ok concat-in-loop@3848 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
      end;
    end;
    pSeq.Add(ExtraN = 0, Extra);
    var Msg: string:= '';
    if (Length(Want) > 0) and (Length(P) > 0) then
      for var O: TJSONObject in P do
        if LineOf(O) = Want[0] then
        begin
          Msg:= O.GetValue<string>('message', '');
          Break;
        end;
    pSeq.Add(TRegEx.IsMatch(Msg, '"I"') and TRegEx.IsMatch(Msg, '"N"') and TRegEx.IsMatch(Msg, '"S"'), Msg);
    pSeq.Add(Length(N) = 0, 'n=' + IntToStr(Length(N)));
    pSeq.Add(Length(D) = 0, 'n=' + IntToStr(Length(D)));
    var Cat: string:= EngOut(['rules', '--json'], pWork);
    var Rows: Integer:= 0;
    var Off: Boolean:= False;
    var BugPat: Boolean:= False;
    var CV: TJSONValue:= TJSONObject.ParseJSONValue(Cat);
    try
      var Arr: TJSONValue:= nil;
      if CV is TJSONObject then
        Arr:= TJSONObject(CV).GetValue('rules');
      if Arr is TJSONArray then
        for var E: TJSONValue in TJSONArray(Arr) do
          if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('id', '') = RULE) then
          begin
            Inc(Rows);
            Off:= not TJSONObject(E).GetValue<Boolean>('default_enabled', True);
            BugPat:= TJSONObject(E).GetValue<string>('category', '') = 'bug-patterns';
          end;
    finally
      CV.Free;
    end;
    pSeq.Add((Rows = 1) and Off and BugPat, 'rows=' + IntToStr(Rows));
    pSeq.Add((Length(A) = Length(P) + Length(N)) and (Length(A) > 0), Format('lint-all=%d per-file=%d', [Length(A), Length(P) + Length(N)]));
  finally
    FreeAll(P);
    FreeAll(N);
    FreeAll(D);
    FreeAll(A);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('ps2406r5');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLPs2406V166R5Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLPs2406V166R5Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2406V166R5Test.Ps2406V166R5Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Ps2406V166R5Check', CHECKS);
  TDUnitX.RegisterTestFixture(TDLPs2406V166R5Test);

end.
