unit DLT.T2d3.ConvertRules;

/// <summary>convert-validate headless: the reFind-superset conversion-rules DSL parser (`--print-parsed`) and the
/// index-aware path validator: every directive parses, #mapping / #apply and its tolerant forms, a From-only
/// #convert / #useswap / #migrate keeps no dangling arrow, a good #link validates, a bad one names the bogus path,
/// an unknown directive and an undeclared #apply exit 1, a missing or unreadable --rules exits 2.</summary>
/// <remarks>Twin of tests\autotest\run_convert_rules.ps1 (~70 checks -> 20 tests, each asserting a labelled group;
/// a failure message names the pattern that did not match). Fixture PropFix.pas and every rules file are inline.
/// Category t2d3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  DLT.Engine;

type
  /// <summary>run_convert_rules.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@a1ce -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2d3')]
  TDLT2d3ConvertRulesTest = class
  strict private
    FWork, FDb: string;
    FRuns: TDictionary<string, TDLRunResult>;
    FIndexExit: Integer;
    procedure Go(const pKey: string; const pArgs: array of string);
    function Rf(const pName, pText: string): string;
    function Res(const pKey: string): TDLRunResult;
    function Both(const pKey: string): string;
    function Code(const pKey: string): Integer;
    function StdOut(const pKey: string): string;
    procedure ExpectAll(const pText: string; const pPairs: array of string);
  public
    /// <summary>Stages the rules files and the fixture, indexes it and runs every verb once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the run table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>a: print-parsed exits 0 and reports 10 rules.</summary>
    [Test] procedure Parsed_TenRules;
    /// <summary>a: each directive shows its parsed fields.</summary>
    [Test] procedure Parsed_DirectiveFields;
    /// <summary>a: #use / #useswap rules parse (3 rules).</summary>
    [Test] procedure Units_Parse;
    /// <summary>b: the fixture indexes and a good #link validates OK.</summary>
    [Test] procedure Good_ValidatesOk;
    /// <summary>b: a bad #link exits 1 and names Bogus.Path.</summary>
    [Test] procedure Bad_NamesBogusPath;
    /// <summary>b: a ??? stub is tolerated (exit 0).</summary>
    [Test] procedure Stub_Tolerated;
    /// <summary>b: an unknown directive exits 1.</summary>
    [Test] procedure Unknown_Exit1;
    /// <summary>#mapping / #apply are recognised, not unknown directives.</summary>
    [Test] procedure Mapping_Recognised;
    /// <summary>A call without --rules exits 2.</summary>
    [Test] procedure NoRules_Exit2;
    /// <summary>A #mapping repro parses all six rules and keeps its fields.</summary>
    [Test] procedure Mapping_Repro;
    /// <summary>Tolerant #mapping forms all parse without error.</summary>
    [Test] procedure Mapping_Tolerant;
    /// <summary>A generic target stays one entry; the sibling split is top-level only.</summary>
    [Test] procedure Mapping_Generic;
    /// <summary>An undeclared #apply exits 1, names the mapping and says what is wrong first.</summary>
    [Test] procedure Apply_Undeclared;
    /// <summary>Control: a declared #apply exits 0.</summary>
    [Test] procedure Apply_DeclaredControl;
    /// <summary>R27a-c: a From-only #convert reports a missing To type and prints no dangling arrow.</summary>
    [Test] procedure R27_ConvertFromOnly;
    /// <summary>R27d-e: a #useswap with no New unit is reported.</summary>
    [Test] procedure R27_UseswapNoNew;
    /// <summary>R27f: control, normal #convert and #useswap parse unchanged.</summary>
    [Test] procedure R27_NormalControl;
    /// <summary>R27g-h: a From-only #migrate keeps Old; the control parses unchanged.</summary>
    [Test] procedure R27_Migrate;
    /// <summary>A bare #mapping Name counts as a declaration.</summary>
    [Test] procedure Mapping_BareDeclaration;
    /// <summary>An unreadable --rules exits 2.</summary>
    [Test] procedure Unreadable_Exit2;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  RULES_ALL = '// this comment line is ignored'#10'; so is this one'#10'#unuse BDE'#10'#remove SessionName'#10'#remove DFM: Origin'#10 +
    '#migrate TTable -> TFDTable, FireDAC.Comp.Client'#10'#convert TTable -> TFDTable, FireDAC.Comp.Client'#10 +
    '#link Name <- Inner.Shade'#10'#default Name = ''x'''#10'#note carry this human text'#10'#ignore TabOrder'#10 +
    'FindThis -> ReplaceThat'#10;
  RULES_UNITS = '#use imcFOLDERS'#10'#useswap FOLDERDEF -> imcFOLDERS'#10'#useswap ovcTable -> cxGrid, cxGridDBTableView'#10;
  PROP_BODY = 'unit PropFix;'#10#10'interface'#10#10'type'#10'  TInner = class(TPersistent)'#10'  private'#10'    FShade: Integer;'#10 +
    '  published'#10'    property Shade: Integer read FShade write FShade;'#10'  end;'#10#10'  TOuter = class(TPersistent)'#10 +
    '  private'#10'    FInner: TInner;'#10'    FName: string;'#10'  published'#10'    property Inner: TInner read FInner write FInner;'#10 +
    '    property Name: string read FName write FName;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  MAP_XYZ = '#mapping XYZStyle from XYZ.TXYZButtonStyle to cxButtons.TcxButton, cxButtons.TcxBigButton'#10 +
    '#mapping XYZStyle #when Style = stOK -> Default = True, ModalResult = mrOk'#10'#mapping XYZStyle #else -> ModalResult = mrNone'#10 +
    '#convert XYZ.TXYZToggleButton -> cxButtons.TcxButton'#10'  #apply XYZStyle'#10;
  MAP_REPRO = '#mapping FontStyleMap from Vcl.Graphics.TFontStyle to Vcl.Graphics.TFont'#10 +
    '#mapping FontStyleMap #when Style = fsBold -> Height = 12'#10'#mapping FontStyleMap #else                -> Height = 8'#10#10 +
    '#convert Vcl.Graphics.TFont -> Vcl.Graphics.TFont'#10'  #apply FontStyleMap'#10'#link Color <- Color'#10;
  MAP_TOL = '#mapping BareName'#10'#mapping NoArrow #when Style = fsBold'#10'#mapping NoArrowElse #else'#10 +
    '#mapping NoTo from Vcl.Graphics.TFontStyle'#10;
  MAP_GEN = '#mapping G1 from U.TEnum to U.TList<A,B>'#10'#mapping G2 from U.TEnum to U.TList<A,B>,U.TOther'#10;

procedure TDLT2d3ConvertRulesTest.Go(const pKey: string; const pArgs: array of string);
begin
  FRuns.AddOrSetValue(pKey, TDA.Run(pArgs, FWork));
end;

function TDLT2d3ConvertRulesTest.Rf(const pName, pText: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDA.Write(Result, pText);
end;

function TDLT2d3ConvertRulesTest.Res(const pKey: string): TDLRunResult;
begin
  if not FRuns.TryGetValue(pKey, Result) then
    raise EArgumentException.Create('no run ' + pKey);
end;

function TDLT2d3ConvertRulesTest.Both(const pKey: string): string;
begin
  Result:= Res(pKey).Both;
end;

function TDLT2d3ConvertRulesTest.Code(const pKey: string): Integer;
begin
  Result:= Res(pKey).ExitCode;
end;

function TDLT2d3ConvertRulesTest.StdOut(const pKey: string): string;
begin
  Result:= Res(pKey).StdOut;
end;

procedure TDLT2d3ConvertRulesTest.ExpectAll(const pText: string; const pPairs: array of string);
begin
  var I: Integer:= 0;
  while I < Length(pPairs) do
  begin
    Assert.IsTrue(TDA.Rx(pText, pPairs[I + 1]), 'no match for ' + pPairs[I] + ' /' + pPairs[I + 1] + '/ in: ' + pText);
    Inc(I, 2);
  end;
end;

procedure TDLT2d3ConvertRulesTest.SetupFixture;
begin
  FRuns:= TDictionary<string, TDLRunResult>.Create;
  FWork:= TDLWorkDir.New('t2d3-convrules');
  Go('all', ['convert-validate', '--rules', Rf('rules-all.txt', RULES_ALL), '--print-parsed']);
  Go('units', ['convert-validate', '--rules', Rf('rules-units.txt', RULES_UNITS), '--print-parsed']);
  var Fx: string:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(Fx);
  TDA.Write(TPath.Combine(Fx, 'PropFix.pas'), PROP_BODY);
  FDb:= TPath.Combine(FWork, 'propfix.sqlite');
  FIndexExit:= TDA.Run(['index', Fx, '--db', FDb], FWork).ExitCode;
  Go('good', ['convert-validate', '--rules', Rf('rules-good.txt', '#link Name <- Inner.Shade'#10), '--from', 'PropFix.TOuter', '--to',
    'PropFix.TOuter', '--db', FDb]);
  Go('bad', ['convert-validate', '--rules', Rf('rules-bad.txt', '#link Bogus.Path <- Name'#10), '--from', 'PropFix.TOuter', '--to',
    'PropFix.TOuter', '--db', FDb]);
  Go('stub', ['convert-validate', '--rules', Rf('rules-stub.txt', '#link Name <- ???'#10), '--from', 'PropFix.TOuter', '--to',
    'PropFix.TOuter', '--db', FDb]);
  Go('unk', ['convert-validate', '--rules', Rf('rules-unknown.txt', '#frobnicate whatever'#10), '--print-parsed']);
  Go('mapxyz', ['convert-validate', '--rules', Rf('rules-mapping.txt', MAP_XYZ), '--print-parsed']);
  Go('norules', ['convert-validate']);
  Go('repro', ['convert-validate', '--rules', Rf('mapping-repro.rules', MAP_REPRO), '--print-parsed']);
  Go('tol', ['convert-validate', '--rules', Rf('mapping-tolerant.rules', MAP_TOL), '--print-parsed']);
  Go('gen', ['convert-validate', '--rules', Rf('mapping-generic.rules', MAP_GEN), '--print-parsed']);
  Go('undec', ['convert-validate', '--rules', Rf('mapping-undeclared.rules', '#convert A -> B'#10'#apply Nope'#10)]);
  Go('dec', ['convert-validate', '--rules', Rf('mapping-declared.rules', '#mapping Nope from U.TE to U.TC'#10'#convert A -> B'#10'#apply Nope'#10)]);
  var Fo: string:= Rf('from-only.rules', '#convert TButton -> '#10'#link Caption <- Caption'#10);
  Go('fo', ['convert-validate', '--rules', Fo]);
  Go('foParsed', ['convert-validate', '--rules', Fo, '--print-parsed']);
  Go('us', ['convert-validate', '--rules', Rf('useswap-only.rules', '#useswap OldU -> '#10)]);
  Go('ok', ['convert-validate', '--rules', Rf('convert-normal.rules', '#convert A -> B'#10'#link Caption <- Caption'#10'#useswap OldU -> NewU'#10),
    '--print-parsed']);
  Go('mi', ['convert-validate', '--rules', Rf('migrate-only.rules', '#migrate Foo -> '#10'#migrate Foo -> Bar'#10), '--print-parsed']);
  Go('bare', ['convert-validate', '--rules', Rf('mapping-baredecl.rules', '#mapping Nope'#10'#convert A -> B'#10'#apply Nope'#10)]);
  Go('miss', ['convert-validate', '--rules', TPath.Combine(FWork, 'does-not-exist.txt')]);
end;

procedure TDLT2d3ConvertRulesTest.TearDownFixture;
begin
  FRuns.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3ConvertRulesTest.Parsed_TenRules;
begin
  Assert.AreEqual(0, Code('all'), Both('all'));
  ExpectAll(StdOut('all'), ['10 rules', 'parsed 10 rule']);
end;

procedure TDLT2d3ConvertRulesTest.Parsed_DirectiveFields;
begin
  ExpectAll(StdOut('all'), ['unuse UnitName=BDE', 'unuse.*BDE', 'remove SessionName', 'remove.*SessionName', 'remove DFM-only Origin',
    'remove.*Origin', 'migrate New=TFDTable', 'migrate.*TFDTable', 'convert', 'convert.*TTable.*TFDTable', 'link', 'link.*Name.*Inner\.Shade',
    'default', 'default.*Name', 'note', 'note', 'ignore', 'ignore.*TabOrder', 'pcre escape hatch', 'pcre.*FindThis.*ReplaceThat']);
end;

procedure TDLT2d3ConvertRulesTest.Units_Parse;
begin
  Assert.AreEqual(0, Code('units'), Both('units'));
  ExpectAll(StdOut('units'), ['3 rules', 'parsed 3 rule', 'use rule', 'use imcFOLDERS', 'useswap rule', 'useswap FOLDERDEF',
    'useswap multi units', 'cxGridDBTableView']);
end;

procedure TDLT2d3ConvertRulesTest.Good_ValidatesOk;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit');
  Assert.AreEqual(0, Code('good'), Both('good'));
  Assert.IsTrue(TDA.Rx(StdOut('good'), 'OK'), Both('good'));
end;

procedure TDLT2d3ConvertRulesTest.Bad_NamesBogusPath;
begin
  Assert.AreEqual(1, Code('bad'), Both('bad'));
  Assert.IsTrue(TDA.Rx(StdOut('bad'), 'Bogus\.Path'), Both('bad'));
end;

procedure TDLT2d3ConvertRulesTest.Stub_Tolerated;
begin
  Assert.AreEqual(0, Code('stub'), Both('stub'));
end;

procedure TDLT2d3ConvertRulesTest.Unknown_Exit1;
begin
  Assert.AreEqual(1, Code('unk'), Both('unk'));
end;

procedure TDLT2d3ConvertRulesTest.Mapping_Recognised;
begin
  Assert.AreEqual(0, Code('mapxyz'), Both('mapxyz'));
  Assert.IsFalse(TDA.Rx(StdOut('mapxyz'), 'unknown directive: #mapping'), 'a #mapping line was reported unknown: ' + StdOut('mapxyz'));
  Assert.IsFalse(TDA.Rx(StdOut('mapxyz'), 'unknown directive: #apply'), 'an #apply line was reported unknown: ' + StdOut('mapxyz'));
  Assert.IsTrue(TDA.Rx(StdOut('mapxyz'), 'TXYZToggleButton'), '#convert beside #mapping was lost: ' + StdOut('mapxyz'));
end;

procedure TDLT2d3ConvertRulesTest.NoRules_Exit2;
begin
  Assert.AreEqual(2, Code('norules'), Both('norules'));
end;

procedure TDLT2d3ConvertRulesTest.Mapping_Repro;
begin
  ExpectAll(StdOut('repro'), ['all 6 rules', 'parsed 6 rule\(s\)', 'from/to types', 'mapping FontStyleMap from Vcl\.Graphics\.TFontStyle to Vcl\.Graphics\.TFont',
    '#when condition and set list', 'mapping FontStyleMap #when Style = fsBold -> Height = 12', '#else set list',
    'mapping FontStyleMap #else -> Height = 8', 'apply rule', 'apply FontStyleMap']);
end;

procedure TDLT2d3ConvertRulesTest.Mapping_Tolerant;
begin
  Assert.AreEqual(0, Code('tol'), Both('tol'));
  ExpectAll(StdOut('tol'), ['4 rules', 'parsed 4 rule\(s\)', 'bare name', 'mapping BareName', '#when without arrow', 'mapping NoArrow #when Style = fsBold']);
end;

procedure TDLT2d3ConvertRulesTest.Mapping_Generic;
begin
  ExpectAll(StdOut('gen'), ['generic target one entry', 'mapping G1 from U\.TEnum to U\.TList<A,B>(\r|\n|$)', 'top-level comma split',
    'mapping G2 from U\.TEnum to U\.TList<A,B>, U\.TOther']);
end;

procedure TDLT2d3ConvertRulesTest.Apply_Undeclared;
begin
  Assert.AreEqual(1, Code('undec'), Both('undec'));
  Assert.IsTrue(TDA.Rx(Both('undec'), 'Nope'), 'the message does not name the mapping: ' + Both('undec'));
  var First: string:= '';
  for var L: string in StdOut('undec').Replace(#13#10, #10).Split([#10]) do
    if L.Trim <> '' then
    begin
      First:= L;
      Break;
    end;
  Assert.IsTrue(TDA.Rx(First, 'undeclared mapping'), 'first stdout line: ' + First);
end;

procedure TDLT2d3ConvertRulesTest.Apply_DeclaredControl;
begin
  Assert.AreEqual(0, Code('dec'), Both('dec'));
end;

procedure TDLT2d3ConvertRulesTest.R27_ConvertFromOnly;
begin
  Assert.IsTrue((Code('fo') = 1) and TDA.Rx(StdOut('fo'), '(?m)^line 1: #convert TButton has no To type\r?$'),
    'exit=' + Code('fo').ToString + '; out=' + StdOut('fo'));
  Assert.IsFalse(TDA.Rx(StdOut('fo'), 'TButton ->'), 'dangling arrow in: ' + StdOut('fo'));
  Assert.IsFalse(TDA.Rx(StdOut('foParsed'), 'TButton ->\s*->'), 'doubled arrow in: ' + StdOut('foParsed'));
end;

procedure TDLT2d3ConvertRulesTest.R27_UseswapNoNew;
begin
  Assert.IsTrue((Code('us') = 1) and TDA.Rx(StdOut('us'), '(?m)^line 1: #useswap OldU has no replacement unit\r?$'),
    'exit=' + Code('us').ToString + '; out=' + StdOut('us'));
  Assert.IsFalse(TDA.Rx(StdOut('us'), 'OldU ->'), 'dangling arrow in: ' + StdOut('us'));
end;

procedure TDLT2d3ConvertRulesTest.R27_NormalControl;
begin
  Assert.IsTrue((Code('ok') = 0) and TDA.Rx(StdOut('ok'), '(?m)^line 1: convert A -> B\r?$') and
    TDA.Rx(StdOut('ok'), '(?m)^line 3: useswap OldU -> NewU\s*$'), 'exit=' + Code('ok').ToString + '; out=' + StdOut('ok'));
end;

procedure TDLT2d3ConvertRulesTest.R27_Migrate;
begin
  Assert.IsTrue(TDA.Rx(StdOut('mi'), '(?m)^line 1: migrate Foo -> \s*$') and not TDA.Rx(StdOut('mi'), 'Foo ->\s*->'),
    'From-only #migrate: ' + StdOut('mi'));
  Assert.IsTrue(TDA.Rx(StdOut('mi'), '(?m)^line 2: migrate Foo -> Bar\s*$'), 'control #migrate Foo -> Bar: ' + StdOut('mi'));
end;

procedure TDLT2d3ConvertRulesTest.Mapping_BareDeclaration;
begin
  Assert.AreEqual(0, Code('bare'), Both('bare'));
end;

procedure TDLT2d3ConvertRulesTest.Unreadable_Exit2;
begin
  Assert.AreEqual(2, Code('miss'), Both('miss'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3ConvertRulesTest);

end.
