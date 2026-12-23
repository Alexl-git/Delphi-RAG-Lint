unit DLT.V250fpfix26a.Rules;

/// <summary>2.5 FPFIX26-A: one false-positive shape each of nine FlowChecks / DeadCodeChecks / DeclParityChecks
/// rules, each with a true-positive control that must keep firing.</summary>
/// <remarks>
/// <para>loop-var-after-loop: a for counter re-bound inside a `with` body before the read is silent. Control: the
/// counter read straight after its for loop.</para>
/// <para>create-inside-try: a bare GLOBAL or FIELD target (zero-initialised) is silent. Control: a local target.</para>
/// <para>property-references-itself: `Result := inherited Visible` in the read accessor is silent. Control:
/// `Result := Shown` in Shown's own read accessor.</para>
/// <para>referenced-never-set: a private field whose address is stored (`GPtr26 := @FDrawRec`) is silent. Control: a field
/// only read.</para>
/// <para>message-chain: VCL graphics navigation (Picture.Bitmap.Canvas.Pen) is silent. Control: a five-hop data
/// chain.</para>
/// <para>out-param-not-set: a managed (string) out parameter is silent. Control: an Integer out parameter.</para>
/// <para>object-leak: an inline var whose type comes from a NON-constructor initialiser is silent. Control: an
/// inline var initialised by its constructor and never freed.</para>
/// <para>loop-control-flag: a retry loop whose flag is set as a direct statement of a try's protected part (False in
/// the handler) is silent. Controls: a search loop, and a search wrapped in a try.</para>
/// <para>split-variable: a local whose every store calls the same routine is silent. Control: two callees.</para>
/// <para>One index of four units, one lint-all with the nine rules enabled. Category v250fpfix26a.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of the fixture units, one lint-all.</summary>
  [TestFixture]
  [Category('v250fpfix26a')]
  TDLV250FpFix26aRulesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Hits(const pRule, pFile, pQuoted: string; pLine: Integer = 0): Integer;  // dl:ok primitive-obsession@c4d8 -- REVIEWED 2026-12-23 FPFIX26-A: a test helper's filter arguments, one per TTwinFind field; a record would only rename them
    class function LineOf(const pText, pNeedle: string): Integer; static;
  public
    /// <summary>Writes the units, indexes them and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A for counter re-bound inside a with body before the read is silent.</summary>
    [Test] procedure LoopVar_WithRebind_Silent;
    /// <summary>Control: the counter read right after its for loop is reported.</summary>
    [Test] procedure LoopVar_PlainStale_Reported;
    /// <summary>A bare global target constructed first in its try..finally is silent.</summary>
    [Test] procedure CreateTry_GlobalTarget_Silent;
    /// <summary>A bare field target constructed first in its try..finally is silent.</summary>
    [Test] procedure CreateTry_FieldTarget_Silent;
    /// <summary>Control: a local target is reported.</summary>
    [Test] procedure CreateTry_LocalTarget_Reported;
    /// <summary>`Result := inherited Visible` in the read accessor is silent.</summary>
    [Test] procedure PropSelf_InheritedRead_Silent;
    /// <summary>Control: the accessor reading its own property is reported.</summary>
    [Test] procedure PropSelf_OwnRead_Reported;
    /// <summary>A field whose address is taken is silent.</summary>
    [Test] procedure NeverSet_AddressTaken_Silent;
    /// <summary>Control: a field only read is reported.</summary>
    [Test] procedure NeverSet_OnlyRead_Reported;
    /// <summary>A VCL graphics navigation chain is silent.</summary>
    [Test] procedure Chain_Graphics_Silent;
    /// <summary>Control: a five-hop data chain is reported.</summary>
    [Test] procedure Chain_Data_Reported;
    /// <summary>A managed (string) out parameter left unset on one path is silent.</summary>
    [Test] procedure OutParam_Managed_Silent;
    /// <summary>Control: an Integer out parameter left unset on one path is reported.</summary>
    [Test] procedure OutParam_Integer_Reported;
    /// <summary>An inline var typed by a non-constructor initialiser is silent.</summary>
    [Test] procedure Leak_InferredFromOtherInit_Silent;
    /// <summary>Control: an inline var initialised by its constructor and never freed is reported.</summary>
    [Test] procedure Leak_InlineCtorNeverFreed_Reported;
    /// <summary>A retry loop whose flag is set inside a try is silent.</summary>
    [Test] procedure LoopFlag_RetryInTry_Silent;
    /// <summary>Control: a search loop driven by a flag is reported.</summary>
    [Test] procedure LoopFlag_Search_Reported;
    /// <summary>Control: a search wrapped in a try (the flag set in an if of the protected part, and True in the
    /// handler) is reported.</summary>
    [Test] procedure LoopFlag_SearchInTry_Reported;
    /// <summary>A local whose every store calls the same routine is silent.</summary>
    [Test] procedure Split_SameCallee_Silent;
    /// <summary>Control: a local stored from two different callees is reported.</summary>
    [Test] procedure Split_TwoCallees_Reported;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  CR = #13#10;

  FLOW_UNIT =
    'unit uFlow26;' + CR + 'interface' + CR +
    'type' + CR +
    '  TQ26 = class' + CR + '    Eof: Boolean;' + CR + '    procedure Next;' + CR + '  end;' + CR +
    '  TPlain26 = class' + CR + '    procedure Go;' + CR + '  end;' + CR +
    '  TCtx26 = record' + CR + '    Thing: IInterface;' + CR + '  end;' + CR +
    'procedure WithRebind(const AQ: TQ26);' + CR +
    'procedure PlainStale;' + CR +
    'procedure OutMixed(const AFlag: Boolean; out AText: string; out ANum: Integer);' + CR +
    'function UseCtx(const ACtx: TCtx26): Integer;' + CR +
    'procedure LeakInline;' + CR +
    'implementation' + CR +
    'procedure TQ26.Next;' + CR + 'begin' + CR + '  Eof := True;' + CR + 'end;' + CR +
    'procedure TPlain26.Go;' + CR + 'begin' + CR + 'end;' + CR +
    'procedure WithRebind(const AQ: TQ26);' + CR +
    'var' + CR + '  WI, WN: Integer;' + CR +
    'begin' + CR +
    '  for WI := 0 to 2 do Writeln(WI);' + CR +
    '  with AQ do' + CR +
    '  begin' + CR +
    '    WI := 0;' + CR +
    '    while not Eof do' + CR +
    '    begin' + CR +
    '      Inc(WI);' + CR +
    '      Next;' + CR +
    '    end;' + CR +
    '  end;' + CR +
    '  WN := WI; // after with' + CR +
    '  Writeln(WN);' + CR +
    'end;' + CR +
    'procedure PlainStale;' + CR +
    'var' + CR + '  PJ, PM: Integer;' + CR +
    'begin' + CR +
    '  for PJ := 0 to 2 do Writeln(PJ);' + CR +
    '  PM := PJ; // stale' + CR +
    '  Writeln(PM);' + CR +
    'end;' + CR +
    'procedure OutMixed(const AFlag: Boolean; out AText: string; out ANum: Integer);' + CR +
    'begin' + CR +
    '  if AFlag then' + CR +
    '  begin' + CR +
    '    AText := ''a'';' + CR +
    '    ANum := 1;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'function UseCtx(const ACtx: TCtx26): Integer;' + CR +
    'begin' + CR +
    '  var Inferred := ACtx.Thing;' + CR +
    '  if Inferred = nil then' + CR +
    '    Inferred := TInterfacedObject.Create;' + CR +
    '  Result := Inferred._AddRef;' + CR +
    'end;' + CR +
    'procedure LeakInline;' + CR +
    'begin' + CR +
    '  var Leaky := TPlain26.Create;' + CR +
    '  Leaky.Go;' + CR +
    'end;' + CR +
    'end.' + CR;

  TRY_UNIT =
    'unit uTry26;' + CR + 'interface' + CR +
    'type' + CR +
    '  TObj26 = class' + CR + '    procedure Go;' + CR + '  end;' + CR +
    '  TOwner26 = class' + CR + '  private' + CR + '    FDim: TObj26;' + CR + '  public' + CR +
    '    procedure Build;' + CR + '  end;' + CR +
    'procedure GlobalTarget;' + CR +
    'procedure LocalTarget;' + CR +
    'implementation' + CR +
    'var' + CR + '  GForm26: TObj26;' + CR +
    'procedure TObj26.Go;' + CR + 'begin' + CR + 'end;' + CR +
    'procedure TOwner26.Build;' + CR +
    'begin' + CR +
    '  try' + CR +
    '    FDim := TObj26.Create; // field' + CR +
    '    FDim.Go;' + CR +
    '  finally' + CR +
    '    FDim.Free;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure GlobalTarget;' + CR +
    'begin' + CR +
    '  try' + CR +
    '    GForm26 := TObj26.Create; // global' + CR +
    '    GForm26.Go;' + CR +
    '  finally' + CR +
    '    GForm26.Free;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure LocalTarget;' + CR +
    'var' + CR + '  LocalObj: TObj26;' + CR +
    'begin' + CR +
    '  try' + CR +
    '    LocalObj := TObj26.Create; // local' + CR +
    '    LocalObj.Go;' + CR +
    '  finally' + CR +
    '    LocalObj.Free;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'end.' + CR;

  DECL_UNIT =
    'unit uDecl26;' + CR + 'interface' + CR +
    'type' + CR +
    '  TBaseCtl26 = class' + CR + '  private' + CR + '    FVis: Boolean;' + CR + '  public' + CR +
    '    property Visible: Boolean read FVis;' + CR + '  end;' + CR +
    '  TCalc26 = class(TBaseCtl26)' + CR + '  private' + CR + '    function GetVisible: Boolean;' + CR + '  public' + CR +
    '    property Visible: Boolean read GetVisible;' + CR + '  end;' + CR +
    '  TSelfRead26 = class' + CR + '  private' + CR + '    function GetShown: Boolean;' + CR + '  public' + CR +
    '    property Shown: Boolean read GetShown;' + CR + '  end;' + CR +
    '  TDrawHolder26 = class' + CR + '  private' + CR + '    FDrawRec: Integer;' + CR + '    FNeverSet: Integer;' + CR +
    '    procedure Hook;' + CR + '  public' + CR + '    function Sum: Integer;' + CR + '  end;' + CR +
    'procedure Paint26(const AImg, AOrder: TObject);' + CR +
    'implementation' + CR +
    'var' + CR + '  GPtr26: Pointer;' + CR +
    'function TCalc26.GetVisible: Boolean;' + CR + 'begin' + CR + '  Result := inherited Visible;' + CR + 'end;' + CR +
    'function TSelfRead26.GetShown: Boolean;' + CR + 'begin' + CR + '  Result := Shown;' + CR + 'end;' + CR +
    'procedure TDrawHolder26.Hook;' + CR + 'begin' + CR + '  GPtr26 := @FDrawRec; // as Img.Converter.Params := @FDraw' + CR + 'end;' + CR +
    'function TDrawHolder26.Sum: Integer;' + CR + 'begin' + CR + '  Result := FDrawRec + FNeverSet;' + CR + 'end;' + CR +
    'procedure Paint26(const AImg, AOrder: TObject);' + CR +
    'var' + CR + '  C: Integer;' + CR +
    'begin' + CR +
    '  C := AImg.Picture.Bitmap.Canvas.Pen.Color; // graphics' + CR +
    '  Writeln(C);' + CR +
    '  C := AOrder.Customer.Address.City.Zip.Code; // data' + CR +
    '  Writeln(C);' + CR +
    'end;' + CR +
    'end.' + CR;

  LOOP_UNIT =
    'unit uLoop26;' + CR + 'interface' + CR +
    'procedure DoOpen26(const AQ: TObject);' + CR +
    'procedure RetryOpen(const AQ: TObject);' + CR +
    'procedure SearchIt(const AItems: array of Integer);' + CR +
    'procedure SearchInTry(const ALen: Integer);' + CR +
    'function RunStep(const A: Integer): Integer;' + CR +
    'procedure CheckInt(const A: Integer);' + CR +
    'procedure SameShape;' + CR +
    'procedure TwoRoles;' + CR +
    'implementation' + CR +
    'procedure DoOpen26(const AQ: TObject);' + CR + 'begin' + CR + '  if AQ = nil then raise EArgumentNilException.Create(''q'');' + CR + 'end;' + CR +
    'procedure RetryOpen(const AQ: TObject);' + CR +
    'var' + CR + '  OpenOk: Boolean;' + CR + '  Tries: Integer;' + CR +
    'begin' + CR +
    '  OpenOk := False;' + CR +
    '  Tries := 0;' + CR +
    '  while (not OpenOk) and (Tries < 5) do // retry' + CR +
    '  begin' + CR +
    '    try' + CR +
    '      DoOpen26(AQ);' + CR +
    '      OpenOk := True;' + CR +
    '    except' + CR +
    '      Inc(Tries);' + CR +
    '    end;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure SearchIt(const AItems: array of Integer);' + CR +
    'var' + CR + '  Hit: Boolean;' + CR + '  K: Integer;' + CR +
    'begin' + CR +
    '  Hit := False;' + CR +
    '  K := 0;' + CR +
    '  while (not Hit) and (K < Length(AItems)) do // search' + CR +
    '  begin' + CR +
    '    if AItems[K] = 7 then Hit := True' + CR +
    '    else Inc(K);' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure SearchInTry(const ALen: Integer);' + CR +
    'var' + CR + '  Done26: Boolean;' + CR + '  W: Integer;' + CR +
    'begin' + CR +
    '  Done26 := False;' + CR +
    '  W := 1;' + CR +
    '  while not Done26 do // search in try' + CR +
    '  begin' + CR +
    '    try' + CR +
    '      if ALen < W * 10 then Done26 := True' + CR +
    '      else Inc(W);' + CR +
    '    except' + CR +
    '      Done26 := True;' + CR +
    '    end;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'function RunStep(const A: Integer): Integer;' + CR + 'begin' + CR + '  Result := A * 2;' + CR + 'end;' + CR +
    'procedure CheckInt(const A: Integer);' + CR + 'begin' + CR + '  if A < 0 then Writeln(A);' + CR + 'end;' + CR +
    'procedure SameShape;' + CR +
    'var' + CR + '  StepR: Integer;' + CR +
    'begin' + CR +
    '  StepR := RunStep(1);' + CR +
    '  CheckInt(StepR);' + CR +
    '  StepR := RunStep(2); // same callee' + CR +
    '  CheckInt(StepR);' + CR +
    'end;' + CR +
    'procedure TwoRoles;' + CR +
    'var' + CR + '  Mixed: Integer;' + CR +
    'begin' + CR +
    '  Mixed := RunStep(1);' + CR +
    '  CheckInt(Mixed);' + CR +
    '  Mixed := Length(''abc''); // other callee' + CR +
    '  CheckInt(Mixed);' + CR +
    'end;' + CR +
    'end.' + CR;

{ TDLV250FpFix26aRulesTest }

procedure TDLV250FpFix26aRulesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v250fpfix26a');
  FFx.Put('src\uFlow26.pas', FLOW_UNIT);
  FFx.Put('src\uTry26.pas', TRY_UNIT);
  FFx.Put('src\uDecl26.pas', DECL_UNIT);
  FFx.Put('src\uLoop26.pas', LOOP_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--rule', 'loop-var-after-loop,create-inside-try,property-references-itself,referenced-never-set,'
      + 'message-chain,out-param-not-set,object-leak,loop-control-flag,split-variable',
    '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLV250FpFix26aRulesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV250FpFix26aRulesTest.Hits(const pRule, pFile, pQuoted: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in FAll do
  begin
    if not (SameText(F.Rule, pRule) and SameText(F.FileName, pFile)) then Continue;
    if (pLine <> 0) and (F.Line <> pLine) then Continue;
    if pQuoted.IsEmpty or ContainsText(F.Msg, '"' + pQuoted + '"') then Inc(Result);
  end;
end;

class function TDLV250FpFix26aRulesTest.LineOf(const pText, pNeedle: string): Integer;
begin
  var Lines: TArray<string>:= pText.Split([CR]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pNeedle) then Exit(I + 1);
  Result:= -1;
end;

procedure TDLV250FpFix26aRulesTest.LoopVar_WithRebind_Silent;
begin
  Assert.AreEqual(0, Hits('loop-var-after-loop', 'uFlow26.pas', 'WI'));
end;

procedure TDLV250FpFix26aRulesTest.LoopVar_PlainStale_Reported;
begin
  Assert.AreEqual(1, Hits('loop-var-after-loop', 'uFlow26.pas', 'PJ'));
end;

procedure TDLV250FpFix26aRulesTest.CreateTry_GlobalTarget_Silent;
begin
  Assert.AreEqual(0, Hits('create-inside-try', 'uTry26.pas', '', LineOf(TRY_UNIT, '// global')));
end;

procedure TDLV250FpFix26aRulesTest.CreateTry_FieldTarget_Silent;
begin
  Assert.AreEqual(0, Hits('create-inside-try', 'uTry26.pas', '', LineOf(TRY_UNIT, '// field')));
end;

procedure TDLV250FpFix26aRulesTest.CreateTry_LocalTarget_Reported;
begin
  Assert.AreEqual(1, Hits('create-inside-try', 'uTry26.pas', '', LineOf(TRY_UNIT, '// local')));
end;

procedure TDLV250FpFix26aRulesTest.PropSelf_InheritedRead_Silent;
begin
  Assert.AreEqual(0, Hits('property-references-itself', 'uDecl26.pas', 'Visible'));
end;

procedure TDLV250FpFix26aRulesTest.PropSelf_OwnRead_Reported;
begin
  Assert.AreEqual(1, Hits('property-references-itself', 'uDecl26.pas', 'Shown'));
end;

procedure TDLV250FpFix26aRulesTest.NeverSet_AddressTaken_Silent;
begin
  Assert.AreEqual(0, Hits('referenced-never-set', 'uDecl26.pas', 'FDrawRec'));
end;

procedure TDLV250FpFix26aRulesTest.NeverSet_OnlyRead_Reported;
begin
  Assert.AreEqual(1, Hits('referenced-never-set', 'uDecl26.pas', 'FNeverSet'));
end;

procedure TDLV250FpFix26aRulesTest.Chain_Graphics_Silent;
begin
  Assert.AreEqual(0, Hits('message-chain', 'uDecl26.pas', '', LineOf(DECL_UNIT, '// graphics')));
end;

procedure TDLV250FpFix26aRulesTest.Chain_Data_Reported;
begin
  Assert.AreEqual(1, Hits('message-chain', 'uDecl26.pas', '', LineOf(DECL_UNIT, '// data')));
end;

procedure TDLV250FpFix26aRulesTest.OutParam_Managed_Silent;
begin
  Assert.AreEqual(0, Hits('out-param-not-set', 'uFlow26.pas', 'AText'));
end;

procedure TDLV250FpFix26aRulesTest.OutParam_Integer_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uFlow26.pas', 'ANum'));
end;

procedure TDLV250FpFix26aRulesTest.Leak_InferredFromOtherInit_Silent;
begin
  Assert.AreEqual(0, Hits('object-leak', 'uFlow26.pas', 'Inferred'));
end;

procedure TDLV250FpFix26aRulesTest.Leak_InlineCtorNeverFreed_Reported;
begin
  Assert.AreEqual(1, Hits('object-leak', 'uFlow26.pas', 'Leaky'));
end;

procedure TDLV250FpFix26aRulesTest.LoopFlag_RetryInTry_Silent;
begin
  Assert.AreEqual(0, Hits('loop-control-flag', 'uLoop26.pas', '', LineOf(LOOP_UNIT, '// retry')));
end;

procedure TDLV250FpFix26aRulesTest.LoopFlag_Search_Reported;
begin
  Assert.AreEqual(1, Hits('loop-control-flag', 'uLoop26.pas', '', LineOf(LOOP_UNIT, '// search')));
end;

procedure TDLV250FpFix26aRulesTest.LoopFlag_SearchInTry_Reported;
begin
  Assert.AreEqual(1, Hits('loop-control-flag', 'uLoop26.pas', '', LineOf(LOOP_UNIT, '// search in try')));
end;

procedure TDLV250FpFix26aRulesTest.Split_SameCallee_Silent;
begin
  Assert.AreEqual(0, Hits('split-variable', 'uLoop26.pas', 'StepR'));
end;

procedure TDLV250FpFix26aRulesTest.Split_TwoCallees_Reported;
begin
  Assert.AreEqual(1, Hits('split-variable', 'uLoop26.pas', 'Mixed'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250FpFix26aRulesTest);

end.
