unit DLT.V230ormn15.Templates;

/// <summary>2.3 lane ORMN15: the residual the ORMN14 measurement left on a copy of the ORM3 COMMON\OBJECTS tree after
/// `repo upgrade-orm-headers --apply` + `repo update-orm --apply`, fixed in the generator and the header upgrader.</summary>
/// <remarks>
/// <para>Header upgrader (DRagLint.FieldRepo.OrmHeaders, pure text, white box): the i unit's Assign takes pValue, not
/// IValue (param-name-prefix; the u unit's implementation keeps the exempt name Value), both when it converts AssignI and
/// in a pair an earlier upgrade already converted; the self-registering RegisterComponents line of a pre-1.70 u unit
/// carries the generator's component-palette-icon review, and the engine's lint (review-marker-stale / -unused on)
/// agrees that the marker verifies and suppresses the finding, the unmarked line being the positive control.</para>
/// <para>Generator (OrmGenTests.exe --emit-fixture, uORMFIX of the fieldrepo fixture): region 5 (Assign(Imc)) refuses a
/// nil interface with EConvertError instead of an access violation, and regions 4 / 5 copy a TBytes column with Copy()
/// (the v155 ORMASSIGN properties N07 found missing; AssignTo already copies through the setter).</para>
/// <para>Every scratch file lives in one TDLWorkDir folder that TearDownFixture deletes. Category v230ormn15.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture emit cannot run.</summary>
  EOrmN15Setup = class(Exception);

  /// <summary>ORM generator / header upgrader residual of lane ORMN15.</summary>
  [TestFixture]
  [Category('v230ormn15')]
  TDLV230Ormn15Templates = class
  strict private
    FWork: string;
    FOrmFix: string;
    FSetupError: string;
  public
    /// <summary>Emits the fieldrepo fixture once (OrmGenTests.exe --emit-fixture) and reads new\uORMFIX.PAS.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Converting AssignI declares 'Assign(const pValue: Imc&lt;T&gt;)' in the i unit; no IValue is left.</summary>
    [Test] procedure ConvertedPairDeclaresPValue;
    /// <summary>A pair an earlier upgrade converted ('Assign(const IValue: ...)') gets pValue on the next run.</summary>
    [Test] procedure UpgradedPairIValueBecomesPValue;
    /// <summary>A second upgrade of the result changes neither unit.</summary>
    [Test] procedure PairUpgradeIsIdempotent;
    /// <summary>Control: an i unit whose Assign is not the generated one (another parameter name) is left alone.</summary>
    [Test] procedure HandParameterNameIsKept;
    /// <summary>The generated self-registering line of a pre-1.70 u unit gets the component-palette-icon review.</summary>
    [Test] procedure RegisterLineGetsPaletteReview;
    /// <summary>Control: a RegisterComponents line that is not the generated one (two classes, or a comment) is kept.</summary>
    [Test] procedure HandRegisterLineIsKept;
    /// <summary>The engine lints the upgraded unit with no component-palette-icon and no stale or unused marker; the
    /// same unit before the upgrade has the finding (positive control).</summary>
    [Test] procedure ReviewedRegisterLineLintsClean;
    /// <summary>Region 5 refuses a nil interface: its first statement raises EConvertError when Value is nil.</summary>
    [Test] procedure Region5RaisesOnNil;
    /// <summary>Regions 4 and 5 copy the TBytes column RAW with Copy(), not by sharing the array.</summary>
    [Test] procedure AssignCopiesTBytes;
    /// <summary>Control: a column that is not TBytes (NAME, a string) is still assigned directly in region 4.</summary>
    [Test] procedure AssignKeepsPlainColumnsDirect;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths,
  DRagLint.FieldRepo.OrmHeaders;

const
  IDENT = 'TT';
  CRLF = #13#10;
  INTF_OLD = 'unit iTT;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF + '  ImcTT = interface' + CRLF +
    '    procedure AssignI(const IValue: ImcTT);' + CRLF + '  end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'end.' + CRLF;
  INTF_HAND = 'unit iTT;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF + '  ImcTT = interface' + CRLF +
    '    procedure Assign(const AOther: ImcTT);' + CRLF + '  end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'end.' + CRLF;
  REGISTER_LINE = '  RegisterComponents(''Micronite'', [TmcTT]);';
  UNIT_HEAD = 'unit uTT;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  System.Classes, iTT;' + CRLF + CRLF +
    'type' + CRLF + '  TmcTT = class(TComponent, ImcTT)' + CRLF + '  private' + CRLF + '    fA: Integer;' + CRLF +
    '  published' + CRLF + '    procedure Assign(Source: TPersistent); override;' + CRLF +
    '    procedure AssignI(const Value: ImcTT);' + CRLF + '    property A: Integer read fA write fA;' + CRLF + '  end;' + CRLF + CRLF +
    'procedure Register;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'procedure Register;' + CRLF + 'begin' + CRLF;
  UNIT_TAIL = CRLF + 'end;' + CRLF + CRLF + 'procedure TmcTT.Assign(Source: TPersistent);' + CRLF + 'begin' + CRLF +
    '  inherited;' + CRLF + 'end;' + CRLF + CRLF + 'procedure TmcTT.AssignI(const Value: ImcTT);' + CRLF + 'begin' + CRLF +
    '  {$REGION ''DB-RAD 5''}' + CRLF + '  fA:= Value.A;' + CRLF + '  {$ENDREGION ''DB-RAD 5''}' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;
  PAT_PVALUE = '\bprocedure\s+Assign\s*\(\s*const\s+pValue\s*:\s*ImcTT\s*\)\s*;';
  PAT_IVALUE = '\bIValue\b';
  PAT_PALETTE = 'RegisterComponents\(''Micronite'', \[TmcTT\]\);  // dl:ok component-palette-icon@[0-9a-f]{4} -- REVIEWED \d{4}-\d{2}-\d{2} by the drag-lint ORM generator';  { v240 ORMGEN24: dated stamp }
  RULE_PALETTE = 'component-palette-icon';
  MARKER_RULES = 'review-marker-stale,review-marker-unused';
  EMIT_TIMEOUT_MS = 300000;
  MSG_LEN = 400;
  REGION_RX = '\{\$REGION ''DB-RAD %s(?: hash=[0-9a-f]{16})?''\}(.*?)\{\$ENDREGION ''DB-RAD %s''\}';

function UnitText(const pRegisterLine: string): string;
begin
  Result:= UNIT_HEAD + pRegisterLine + UNIT_TAIL;
end;

{ the upgrade the verb runs per table: headers of the u unit, then the AssignI pair }
procedure UpgradePair(const pIntf, pUnit: string; out pNewIntf, pNewUnit: string);
var
  Notes: TStringList;
begin
  Notes:= TStringList.Create;
  try
    UpgradeOrmAssignPair(pIntf, UpgradeOrmHeaderText(pUnit, IDENT, Notes), IDENT, True, Notes, pNewIntf, pNewUnit);
  finally
    Notes.Free;
  end;
end;

function HeaderText(const pUnit: string): string;
var
  Notes: TStringList;
begin
  Notes:= TStringList.Create;
  try
    Result:= UpgradeOrmHeaderText(pUnit, IDENT, Notes);
  finally
    Notes.Free;
  end;
end;

{ the rule ids of a lint --json run over one file (a bare array of findings) }
function LintRules(const pFile, pWork: string): TArray<string>;
begin
  var R: TDLRunResult:= TDLEngine.Run(['lint', pFile, '--library-db', 'none', '--enable', MARKER_RULES, '--json'], pWork);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if V is not TJSONArray then
      raise EOrmN15Setup.Create('lint --json is not an array: ' + Copy(R.Both, 1, MSG_LEN));
    Result:= nil;
    for var Item: TJSONValue in TJSONArray(V) do
      Result:= Result + [(Item as TJSONObject).GetValue<string>('rule')];
  finally
    V.Free;
  end;
end;

function CountOf(const pRules: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var S: string in pRules do
    if S.StartsWith(pRule) then
      Inc(Result);
end;

function RegionBody(const pText, pId: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, Format(REGION_RX, [pId, pId]), [roSingleLine]);
  Result:= if M.Success then M.Groups[1].Value else '';
end;

procedure TDLV230Ormn15Templates.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230ormn15');
  try
    TDirectory.CreateDirectory(FWork);
    var Exe: string:= TDLPaths.Repo('tests\fieldrepo\OrmGenTests.exe');
    if not TFile.Exists(Exe) then
      TDLProcess.Run('cmd.exe', ['/c', TDLPaths.Repo('build\_build_fieldrepo_ormgen_tests_local.bat')], '', EMIT_TIMEOUT_MS);
    var Fx: string:= TPath.Combine(FWork, 'fx');
    var Gen: TDLProcResult:= TDLProcess.Run(Exe, ['--emit-fixture', Fx], FWork, EMIT_TIMEOUT_MS);
    if Gen.ExitCode <> 0 then
      raise EOrmN15Setup.Create('--emit-fixture failed: ' + Copy(Gen.Both, 1, MSG_LEN));
    FOrmFix:= TFile.ReadAllText(TPath.Combine(Fx, 'new\uORMFIX.PAS'));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v230 ORMN15: not swallowed: the message is kept in FSetupError and every generator test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230Ormn15Templates.TearDownFixture;
begin
  if (FWork <> '') and TDirectory.Exists(FWork) then
    TDirectory.Delete(FWork, True);
end;

procedure TDLV230Ormn15Templates.ConvertedPairDeclaresPValue;
var
  NewI, NewL: string;
begin
  UpgradePair(INTF_OLD, UnitText(REGISTER_LINE), NewI, NewL);
  Assert.IsTrue(TRegEx.IsMatch(NewI, PAT_PVALUE), 'i unit: ' + NewI);
  Assert.IsFalse(TRegEx.IsMatch(NewI, PAT_IVALUE), 'IValue left in the i unit: ' + NewI);
  Assert.IsTrue(NewL.Contains('procedure TmcTT.Assign(const Value: ImcTT);'), 'u unit implementation keeps Value: ' + NewL);
end;

procedure TDLV230Ormn15Templates.UpgradedPairIValueBecomesPValue;
var
  NewI, NewL, Again, AgainL: string;
begin
  UpgradePair(INTF_OLD, UnitText(REGISTER_LINE), NewI, NewL);
  { the i unit as the 1.54 .. 2.2 upgrader wrote it }
  var Earlier: string:= TRegEx.Replace(NewI, '\bpValue\b', 'IValue');
  UpgradePair(Earlier, NewL, Again, AgainL);
  Assert.IsTrue(TRegEx.IsMatch(Again, PAT_PVALUE), 'i unit: ' + Again);
  Assert.IsFalse(TRegEx.IsMatch(Again, PAT_IVALUE), 'IValue left: ' + Again);
  Assert.AreEqual(NewL, AgainL, 'the u unit of a converted pair does not change');
end;

procedure TDLV230Ormn15Templates.PairUpgradeIsIdempotent;
var
  NewI, NewL, Again, AgainL: string;
begin
  UpgradePair(INTF_OLD, UnitText(REGISTER_LINE), NewI, NewL);
  UpgradePair(NewI, NewL, Again, AgainL);
  Assert.AreEqual(NewI, Again, 'i unit');
  Assert.AreEqual(NewL, AgainL, 'u unit');
end;

procedure TDLV230Ormn15Templates.HandParameterNameIsKept;
var
  NewI, NewL: string;
begin
  UpgradePair(INTF_HAND, UnitText(REGISTER_LINE), NewI, NewL);
  Assert.AreEqual(INTF_HAND, NewI, 'hand i unit');
end;

procedure TDLV230Ormn15Templates.RegisterLineGetsPaletteReview;
begin
  var Up: string:= HeaderText(UnitText(REGISTER_LINE));
  Assert.IsTrue(TRegEx.IsMatch(Up, PAT_PALETTE), 'no review on the Register line: ' + Up);
  Assert.AreEqual(Up, HeaderText(Up), 'a second upgrade changes nothing');
end;

procedure TDLV230Ormn15Templates.HandRegisterLineIsKept;
begin
  for var Line: string in ['  RegisterComponents(''Micronite'', [TmcTT, TmcOther]);',
    '  RegisterComponents(''Micronite'', [TmcTT]); // mine'] do
  begin
    var Before: string:= UnitText(Line);
    Assert.AreEqual(Before, HeaderText(Before), 'hand line changed: ' + Line);
  end;
end;

procedure TDLV230Ormn15Templates.ReviewedRegisterLineLintsClean;
begin
  var Dir: string:= TPath.Combine(FWork, 'lint');
  TDirectory.CreateDirectory(Dir);
  var Plain: string:= TPath.Combine(Dir, 'uTT.pas');
  TFile.WriteAllText(Plain, UnitText(REGISTER_LINE), TEncoding.ASCII);
  var Before: TArray<string>:= LintRules(Plain, Dir);
  Assert.AreEqual(1, CountOf(Before, RULE_PALETTE), 'control: the unmarked line has the finding: ' + string.Join(',', Before));
  TFile.WriteAllText(Plain, HeaderText(UnitText(REGISTER_LINE)), TEncoding.ASCII);
  var After: TArray<string>:= LintRules(Plain, Dir);
  Assert.AreEqual(0, CountOf(After, RULE_PALETTE), 'marked: ' + string.Join(',', After));
  Assert.AreEqual(0, CountOf(After, 'review-marker-'), 'the marker is stale or unused: ' + string.Join(',', After));
end;

procedure TDLV230Ormn15Templates.Region5RaisesOnNil;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Body: string:= RegionBody(FOrmFix, '5').Trim;
  Assert.IsTrue(TRegEx.IsMatch(Body, '^if\s+not\s+Assigned\(Value\)\s+then\s+begin\s+raise\s+EConvertError\.Create\('), 'region 5: ' + Copy(Body, 1, MSG_LEN));
end;

procedure TDLV230Ormn15Templates.AssignCopiesTBytes;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(RegionBody(FOrmFix, '4'), 'Self\.fRAW\s*:=\s*Copy\(LSource\.RAW\)\s*;'), 'region 4: ' + RegionBody(FOrmFix, '4'));
  Assert.IsTrue(TRegEx.IsMatch(RegionBody(FOrmFix, '5'), '\bfRAW\s*:=\s*Copy\(Value\.RAW\)\s*;'), 'region 5: ' + RegionBody(FOrmFix, '5'));
end;

procedure TDLV230Ormn15Templates.AssignKeepsPlainColumnsDirect;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(RegionBody(FOrmFix, '4'), 'Self\.fNAME\s*:=\s*LSource\.NAME\s*;'), 'region 4: ' + RegionBody(FOrmFix, '4'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230Ormn15Templates);

end.
