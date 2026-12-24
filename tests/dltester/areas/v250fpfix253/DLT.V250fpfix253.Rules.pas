unit DLT.V250fpfix253.Rules;

/// <summary>2.5 FPFIX25-3: three false-positive shapes of the FlowChecks / DeadCodeChecks rules, each with a
/// true-positive control that must keep firing.</summary>
/// <remarks>
/// <para>overwrite-before-read: a best-effort default written before a try..except whose body replaces it, when
/// the value is read only AFTER the enclosing block (the read sits one statement list further out). Control: a
/// plain store overwritten before any read; and the same default when the only read precedes the try.</para>
/// <para>unused-parameter: a method whose name the unit's own .dfm binds to an event property keeps the event's
/// signature, even when its class does not descend from a form by name. Control: an unbound private helper.</para>
/// <para>double-free: a local re-filled by a var / out argument between two Frees is a new object, not a second
/// free of the old one. Controls: Free; Free;, Free; ShowPlan(const); Free; and Free; if Assigned then Free.</para>
/// <para>default-encoding-io: LoadFromFile on a property whose declared type is not a string list (and that the
/// index cannot resolve) moves bytes, not text. Control: the same call on a TStringList property.</para>
/// <para>destructor-without-override: only `Destroy` hides TObject's destructor; a custom-named one is silent.
/// Control: `destructor Destroy;` without override. case-with-too-few-branches: one EMPTY arm plus an else (a
/// kind filter) is silent. Control: one arm with a statement plus an else.</para>
/// <para>One index of six units (one with a .dfm), one lint-all with the rules enabled. Category v250fpfix253.</para>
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
  [Category('v250fpfix253')]
  TDLV250FpFix253RulesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Hits(const pRule, pFile, pQuoted: string; pLine: Integer = 0): Integer;  // dl:ok primitive-obsession@c4d8 -- REVIEWED 2026-12-23 FPFIX25-3: a test helper's filter arguments, one per TTwinFind field; a record would only rename them
    class function LineOf(const pText, pNeedle: string): Integer; static;
  public
    /// <summary>Writes the units, indexes them and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A default before a try..except, read only after the enclosing else block, is silent.</summary>
    [Test] procedure Obr_DefaultReadAfterEnclosingBlock_Silent;
    /// <summary>Control: a store overwritten before any read is reported.</summary>
    [Test] procedure Obr_PlainOverwrite_Reported;
    /// <summary>Control: the same default whose only read comes BEFORE the try is reported.</summary>
    [Test] procedure Obr_DefaultNeverReadAfter_Reported;
    /// <summary>A method bound by the unit's .dfm (AfterOpen = tblAfterOpen) is silent.</summary>
    [Test] procedure UnusedParam_DfmBound_Silent;
    /// <summary>Control: an unbound private helper's unused parameter is reported.</summary>
    [Test] procedure UnusedParam_Unbound_Reported;
    /// <summary>A local re-filled by a var argument between two Frees is silent.</summary>
    [Test] procedure DoubleFree_VarArgRefill_Silent;
    /// <summary>A local re-filled by an out argument of an assignment's call between two Frees is silent.</summary>
    [Test] procedure DoubleFree_OutArgRefill_Silent;
    /// <summary>Control: Free; Free; is reported.</summary>
    [Test] procedure DoubleFree_FreeTwice_Reported;
    /// <summary>Control: a const argument between two Frees does not re-point the local.</summary>
    [Test] procedure DoubleFree_ConstArg_Reported;
    /// <summary>Control: System.Assigned (an untyped var that only tests) does not re-point the local.</summary>
    [Test] procedure DoubleFree_AssignedTest_Reported;
    /// <summary>LoadFromFile on a PROPERTY whose declared type is not a string list (an unindexed drawing
    /// navigator) is silent.</summary>
    [Test] procedure Enc_NonTextProperty_Silent;
    /// <summary>Control: LoadFromFile on a TStringList property is reported.</summary>
    [Test] procedure Enc_StringListProperty_Reported;
    /// <summary>A custom-named destructor beside `Destroy; override` is silent.</summary>
    [Test] procedure Dtor_CustomName_Silent;
    /// <summary>Control: `destructor Destroy;` without override is reported.</summary>
    [Test] procedure Dtor_DestroyNoOverride_Reported;
    /// <summary>A one-arm case whose arm is empty and whose else does the work (a kind filter) is silent.</summary>
    [Test] procedure Case_EmptyArmFilter_Silent;
    /// <summary>Control: a one-arm case whose arm has a statement is reported.</summary>
    [Test] procedure Case_OneArmWithStatement_Reported;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  CR = #13#10;

  OBR_UNIT =
    'unit uObr;' + CR + 'interface' + CR +
    'function LoadSetting(const AName: string): Integer;' + CR +
    'procedure UseInt(const AValue: Integer);' + CR +
    'procedure BestEffortElse(const AFlag: Boolean);' + CR +
    'procedure BestEffortNoReadAfter(const AFlag: Boolean);' + CR +
    'procedure PlainOverwrite;' + CR +
    'implementation' + CR +
    'function LoadSetting(const AName: string): Integer;' + CR +
    'begin' + CR + '  Result := Length(AName);' + CR + 'end;' + CR +
    'procedure UseInt(const AValue: Integer);' + CR +
    'begin' + CR + '  if AValue < 0 then Writeln(AValue);' + CR + 'end;' + CR +
    'procedure BestEffortElse(const AFlag: Boolean);' + CR +
    'var' + CR + '  LimitElse: Integer;' + CR +
    'begin' + CR +
    '  if AFlag then LimitElse := 1' + CR +
    '  else' + CR +
    '  begin' + CR +
    '    // best effort' + CR +
    '    LimitElse := 1500; // default' + CR +
    '    try' + CR +
    '      LimitElse := LoadSetting(''x'');' + CR +
    '    except' + CR +
    '      // ignore' + CR +
    '    end;' + CR +
    '  end;' + CR +
    '  UseInt(LimitElse);' + CR +
    'end;' + CR +
    'procedure BestEffortNoReadAfter(const AFlag: Boolean);' + CR +
    'var' + CR + '  LimitThen: Integer;' + CR +
    'begin' + CR +
    '  if AFlag then' + CR +
    '  begin' + CR +
    '    LimitThen := 1;' + CR +
    '    UseInt(LimitThen);' + CR +
    '  end' + CR +
    '  else' + CR +
    '  begin' + CR +
    '    LimitThen := 1500; // default' + CR +
    '    try' + CR +
    '      LimitThen := LoadSetting(''x'');' + CR +
    '    except' + CR +
    '      // ignore' + CR +
    '    end;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure PlainOverwrite;' + CR +
    'var' + CR + '  PlainN: Integer;' + CR +
    'begin' + CR +
    '  PlainN := 1;' + CR +
    '  PlainN := 2;' + CR +
    '  UseInt(PlainN);' + CR +
    'end;' + CR +
    'end.' + CR;

  UP_UNIT =
    'unit uScreen1;' + CR + 'interface' + CR +
    'type' + CR +
    '  TScreenBase = class' + CR + '  end;' + CR +
    '  TScreen1 = class(TScreenBase)' + CR +
    '    procedure tblAfterOpen(DataSet: TObject; BoundExtra: Integer);' + CR +
    '  private' + CR +
    '    procedure Helper(HelperUnused: Integer);' + CR +
    '  public' + CR +
    '    procedure Run;' + CR +
    '  end;' + CR +
    'implementation' + CR +
    'procedure TScreen1.tblAfterOpen(DataSet: TObject; BoundExtra: Integer);' + CR +
    'begin' + CR + '  Run;' + CR + 'end;' + CR +
    'procedure TScreen1.Helper(HelperUnused: Integer);' + CR +
    'begin' + CR + '  Run;' + CR + 'end;' + CR +
    'procedure TScreen1.Run;' + CR +
    'begin' + CR + '  Helper(1);' + CR + 'end;' + CR +
    'end.' + CR;

  UP_DFM =
    'object Screen1: TScreen1' + CR +
    '  Left = 0' + CR +
    '  object tbl: TObject' + CR +
    '    AfterOpen = tblAfterOpen' + CR +
    '  end' + CR +
    'end' + CR;

  DF_UNIT =
    'unit uDoubleFree;' + CR + 'interface' + CR +
    'type' + CR + '  TPlan = class' + CR + '  end;' + CR +
    'procedure LoadPlan(const AId: Integer; var APlan: TPlan);' + CR +
    'function NextRoot(const AId: Integer; out ARoot: TPlan): Integer;' + CR +
    'procedure ShowPlan(const APlan: TPlan);' + CR +
    'procedure ReloadByVar;' + CR +
    'procedure ReloadByOut;' + CR +
    'procedure FreeTwice;' + CR +
    'procedure ShowThenFree;' + CR +
    'procedure AssignedThenFree;' + CR +
    'implementation' + CR +
    'procedure LoadPlan(const AId: Integer; var APlan: TPlan);' + CR +
    'begin' + CR + '  APlan := TPlan.Create;' + CR + '  if AId < 0 then Writeln(AId);' + CR + 'end;' + CR +
    'function NextRoot(const AId: Integer; out ARoot: TPlan): Integer;' + CR +
    'begin' + CR + '  ARoot := TPlan.Create;' + CR + '  Result := AId;' + CR + 'end;' + CR +
    'procedure ShowPlan(const APlan: TPlan);' + CR +
    'begin' + CR + '  Writeln(APlan.ClassName);' + CR + 'end;' + CR +
    'procedure ReloadByVar;' + CR +
    'var' + CR + '  VarPlan: TPlan;' + CR +
    'begin' + CR +
    '  LoadPlan(1, VarPlan);' + CR + '  VarPlan.Free;' + CR +
    '  LoadPlan(2, VarPlan);' + CR + '  VarPlan.Free;' + CR +
    'end;' + CR +
    'procedure ReloadByOut;' + CR +
    'var' + CR + '  OutPlan: TPlan;' + CR + '  N: Integer;' + CR +
    'begin' + CR +
    '  N := NextRoot(1, OutPlan);' + CR + '  OutPlan.Free;' + CR +
    '  N := N + NextRoot(2, OutPlan);' + CR + '  OutPlan.Free;' + CR +
    '  Writeln(N);' + CR +
    'end;' + CR +
    'procedure FreeTwice;' + CR +
    'var' + CR + '  TwicePlan: TPlan;' + CR +
    'begin' + CR +
    '  TwicePlan := TPlan.Create;' + CR + '  TwicePlan.Free;' + CR + '  TwicePlan.Free;' + CR +
    'end;' + CR +
    'procedure ShowThenFree;' + CR +
    'var' + CR + '  ShownPlan: TPlan;' + CR +
    'begin' + CR +
    '  ShownPlan := TPlan.Create;' + CR + '  ShownPlan.Free;' + CR + '  ShowPlan(ShownPlan);' + CR + '  ShownPlan.Free;' + CR +
    'end;' + CR +
    'procedure AssignedThenFree;' + CR +
    'var' + CR + '  TestedPlan: TPlan;' + CR +
    'begin' + CR +
    '  TestedPlan := TPlan.Create;' + CR + '  TestedPlan.Free;' + CR + '  if Assigned(TestedPlan) then TestedPlan.Free;' + CR +
    'end;' + CR +
    'end.' + CR;

  ENC_UNIT =
    'unit uEnc;' + CR + 'interface' + CR +
    'uses' + CR + '  System.Classes, sgDrawingNavigator;' + CR +
    'type' + CR +
    '  TViewer = class' + CR +
    '  private' + CR +
    '    FNav  : TsgDrawingNavigator;' + CR +
    '    FNotes: TStringList;' + CR +
    '  public' + CR +
    '    procedure Open(const AFileName: string);' + CR +
    '    property PaintNav: TsgDrawingNavigator read FNav;' + CR +
    '    property NoteLines: TStringList read FNotes;' + CR +
    '  end;' + CR +
    'implementation' + CR +
    'procedure TViewer.Open(const AFileName: string);' + CR +
    'begin' + CR +
    '  PaintNav.LoadFromFile(AFileName);' + CR +
    '  NoteLines.LoadFromFile(AFileName);' + CR +
    'end;' + CR +
    'end.' + CR;

  MISC_UNIT =
    'unit uMisc;' + CR + 'interface' + CR +
    'type' + CR +
    '  TKind = (kA, kB, kC);' + CR +
    '  TRec = class' + CR + '  public' + CR +
    '    destructor Destroy; override;' + CR +
    '    destructor FreeFast;' + CR +
    '  end;' + CR +
    '  TBad = class' + CR + '  public' + CR +
    '    destructor Destroy; // hides' + CR +
    '  end;' + CR +
    'function CountAB(const AKinds: array of TKind): Integer;' + CR +
    'function OneArm(const AKind: TKind): Integer;' + CR +
    'implementation' + CR +
    'destructor TRec.Destroy;' + CR + 'begin' + CR + '  inherited;' + CR + 'end;' + CR +
    'destructor TRec.FreeFast;' + CR + 'begin' + CR + '  inherited Destroy;' + CR + 'end;' + CR +
    'destructor TBad.Destroy;' + CR + 'begin' + CR + '  inherited;' + CR + 'end;' + CR +
    'function CountAB(const AKinds: array of TKind): Integer;' + CR +
    'begin' + CR +
    '  Result := 0;' + CR +
    '  for var K in AKinds do' + CR +
    '  begin' + CR +
    '    case K of // filter' + CR +
    '      kA, kB: ; // accepted kinds' + CR +
    '    else' + CR +
    '      Continue;' + CR +
    '    end;' + CR +
    '    Inc(Result);' + CR +
    '  end;' + CR +
    'end;' + CR +
    'function OneArm(const AKind: TKind): Integer;' + CR +
    'begin' + CR +
    '  case AKind of // one arm' + CR +
    '    kA: Result := 1;' + CR +
    '  else' + CR +
    '    Result := 2;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'end.' + CR;

{ TDLV250FpFix253RulesTest }

procedure TDLV250FpFix253RulesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v250fpfix253');
  FFx.Put('src\uObr.pas', OBR_UNIT);
  FFx.Put('src\uScreen1.pas', UP_UNIT);
  FFx.Put('src\uScreen1.dfm', UP_DFM);
  FFx.Put('src\uDoubleFree.pas', DF_UNIT);
  FFx.Put('src\uEnc.pas', ENC_UNIT);
  FFx.Put('src\uMisc.pas', MISC_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--rule', 'overwrite-before-read,unused-parameter,double-free,default-encoding-io,'
      + 'destructor-without-override,case-with-too-few-branches',
    '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLV250FpFix253RulesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV250FpFix253RulesTest.Hits(const pRule, pFile, pQuoted: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in FAll do
  begin
    if not (SameText(F.Rule, pRule) and SameText(F.FileName, pFile)) then Continue;
    if (pLine <> 0) and (F.Line <> pLine) then Continue;
    if pQuoted.IsEmpty or ContainsText(F.Msg, '"' + pQuoted + '"') then Inc(Result);
  end;
end;

class function TDLV250FpFix253RulesTest.LineOf(const pText, pNeedle: string): Integer;
begin
  var Lines: TArray<string>:= pText.Split([CR]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pNeedle) then Exit(I + 1);
  Result:= -1;
end;

procedure TDLV250FpFix253RulesTest.Obr_DefaultReadAfterEnclosingBlock_Silent;
begin
  Assert.AreEqual(0, Hits('overwrite-before-read', 'uObr.pas', 'limitelse'));
end;

procedure TDLV250FpFix253RulesTest.Obr_PlainOverwrite_Reported;
begin
  Assert.AreEqual(1, Hits('overwrite-before-read', 'uObr.pas', 'plainn'));
end;

procedure TDLV250FpFix253RulesTest.Obr_DefaultNeverReadAfter_Reported;
begin
  Assert.AreEqual(1, Hits('overwrite-before-read', 'uObr.pas', 'limitthen', LineOf(OBR_UNIT, 'LimitThen := 1500;')));
end;

procedure TDLV250FpFix253RulesTest.UnusedParam_DfmBound_Silent;
begin
  Assert.AreEqual(0, Hits('unused-parameter', 'uScreen1.pas', 'DataSet') + Hits('unused-parameter', 'uScreen1.pas', 'BoundExtra'));
end;

procedure TDLV250FpFix253RulesTest.UnusedParam_Unbound_Reported;
begin
  Assert.AreEqual(1, Hits('unused-parameter', 'uScreen1.pas', 'HelperUnused'));
end;

procedure TDLV250FpFix253RulesTest.DoubleFree_VarArgRefill_Silent;
begin
  Assert.AreEqual(0, Hits('double-free', 'uDoubleFree.pas', 'VarPlan'));
end;

procedure TDLV250FpFix253RulesTest.DoubleFree_OutArgRefill_Silent;
begin
  Assert.AreEqual(0, Hits('double-free', 'uDoubleFree.pas', 'OutPlan'));
end;

procedure TDLV250FpFix253RulesTest.DoubleFree_FreeTwice_Reported;
begin
  Assert.AreEqual(1, Hits('double-free', 'uDoubleFree.pas', 'TwicePlan'));
end;

procedure TDLV250FpFix253RulesTest.DoubleFree_ConstArg_Reported;
begin
  Assert.AreEqual(1, Hits('double-free', 'uDoubleFree.pas', 'ShownPlan'));
end;

procedure TDLV250FpFix253RulesTest.DoubleFree_AssignedTest_Reported;
begin
  Assert.AreEqual(1, Hits('double-free', 'uDoubleFree.pas', 'TestedPlan'));
end;

procedure TDLV250FpFix253RulesTest.Enc_NonTextProperty_Silent;
begin
  Assert.AreEqual(0, Hits('default-encoding-io', 'uEnc.pas', '', LineOf(ENC_UNIT, 'PaintNav.LoadFromFile')));
end;

procedure TDLV250FpFix253RulesTest.Enc_StringListProperty_Reported;
begin
  Assert.AreEqual(1, Hits('default-encoding-io', 'uEnc.pas', '', LineOf(ENC_UNIT, 'NoteLines.LoadFromFile')));
end;

procedure TDLV250FpFix253RulesTest.Dtor_CustomName_Silent;
begin
  Assert.AreEqual(0, Hits('destructor-without-override', 'uMisc.pas', '', LineOf(MISC_UNIT, 'destructor FreeFast;')));
end;

procedure TDLV250FpFix253RulesTest.Dtor_DestroyNoOverride_Reported;
begin
  Assert.AreEqual(1, Hits('destructor-without-override', 'uMisc.pas', '', LineOf(MISC_UNIT, 'destructor Destroy; // hides')));
end;

procedure TDLV250FpFix253RulesTest.Case_EmptyArmFilter_Silent;
begin
  Assert.AreEqual(0, Hits('case-with-too-few-branches', 'uMisc.pas', '', LineOf(MISC_UNIT, 'case K of // filter')));
end;

procedure TDLV250FpFix253RulesTest.Case_OneArmWithStatement_Reported;
begin
  Assert.AreEqual(1, Hits('case-with-too-few-branches', 'uMisc.pas', '', LineOf(MISC_UNIT, 'case AKind of // one arm')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250FpFix253RulesTest);

end.
