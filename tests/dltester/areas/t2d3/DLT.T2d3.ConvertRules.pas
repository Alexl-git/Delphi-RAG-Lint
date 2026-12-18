unit DLT.T2d3.ConvertRules;

/// <summary>convert-validate headless: the reFind-superset conversion-rules DSL parser (`--print-parsed`) and the
/// index-aware path validator: every directive parses, #mapping / #apply and its tolerant forms, a From-only
/// #convert / #useswap / #migrate keeps no dangling arrow, a good #link validates, a bad one names the bogus path,
/// an unknown directive and an undeclared #apply exit 1, a missing or unreadable --rules exits 2.</summary>
/// <remarks>Twin of tests\autotest\run_convert_rules.ps1 (54 checks -> 54 tests, one per printed check, same order;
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
    procedure Has(const pKey, pPattern: string);
  public
    /// <summary>Stages the rules files and the fixture, indexes it and runs every verb once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the run table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>a: parse-only exits 0.</summary>
    [Test] procedure Parsed_ExitsZero;
    /// <summary>a: print-parsed reports 10 rules.</summary>
    [Test] procedure Parsed_TenRules;
    /// <summary>a: unuse UnitName=BDE.</summary>
    [Test] procedure Parsed_Unuse;
    /// <summary>a: remove PropName=SessionName.</summary>
    [Test] procedure Parsed_RemoveProp;
    /// <summary>a: remove DFM-only Origin.</summary>
    [Test] procedure Parsed_RemoveDfmOnly;
    /// <summary>a: migrate New=TFDTable.</summary>
    [Test] procedure Parsed_Migrate;
    /// <summary>a: convert present.</summary>
    [Test] procedure Parsed_Convert;
    /// <summary>a: link present.</summary>
    [Test] procedure Parsed_Link;
    /// <summary>a: default present.</summary>
    [Test] procedure Parsed_Default;
    /// <summary>a: note present.</summary>
    [Test] procedure Parsed_Note;
    /// <summary>a: ignore present.</summary>
    [Test] procedure Parsed_Ignore;
    /// <summary>a: pcre escape-hatch present.</summary>
    [Test] procedure Parsed_PcreHatch;
    /// <summary>a2: unit-rules parse-only exits 0.</summary>
    [Test] procedure Units_ExitsZero;
    /// <summary>a2: unit-rules parsed 3 rules.</summary>
    [Test] procedure Units_ThreeRules;
    /// <summary>a2: use rule present.</summary>
    [Test] procedure Units_UseRule;
    /// <summary>a2: useswap rule present.</summary>
    [Test] procedure Units_UseswapRule;
    /// <summary>a2: useswap multi units.</summary>
    [Test] procedure Units_UseswapMulti;
    /// <summary>b: the PropFix fixture indexes (exit 0).</summary>
    [Test] procedure Index_ExitsZero;
    /// <summary>b: good rules exit 0.</summary>
    [Test] procedure Good_ExitsZero;
    /// <summary>b: good rules print OK.</summary>
    [Test] procedure Good_PrintsOk;
    /// <summary>b: bad rules exit 1.</summary>
    [Test] procedure Bad_Exit1;
    /// <summary>b: bad rules name Bogus.Path.</summary>
    [Test] procedure Bad_NamesBogusPath;
    /// <summary>b: a ??? stub is tolerated (exit 0).</summary>
    [Test] procedure Stub_Tolerated;
    /// <summary>b: an unknown directive exits 1.</summary>
    [Test] procedure Unknown_Exit1;
    /// <summary>#mapping / #apply parse exits 0.</summary>
    [Test] procedure Mapping_ParseExit0;
    /// <summary>#mapping is not an unknown directive.</summary>
    [Test] procedure Mapping_NotUnknown;
    /// <summary>#apply is not an unknown directive.</summary>
    [Test] procedure Apply_NotUnknown;
    /// <summary>#convert beside #mapping is still parsed.</summary>
    [Test] procedure Mapping_ConvertAlongside;
    /// <summary>A call without --rules exits 2.</summary>
    [Test] procedure NoRules_Exit2;
    /// <summary>The INBOX repro parses all 6 rules.</summary>
    [Test] procedure Repro_SixRules;
    /// <summary>A mapping declaration keeps its from/to types.</summary>
    [Test] procedure Repro_FromTo;
    /// <summary>A mapping #when keeps its condition and set list.</summary>
    [Test] procedure Repro_WhenKeepsSet;
    /// <summary>A mapping #else keeps its set list.</summary>
    [Test] procedure Repro_ElseKeepsSet;
    /// <summary>#apply is parsed as its own rule.</summary>
    [Test] procedure Repro_ApplyOwnRule;
    /// <summary>Tolerant mapping forms all parse (4 rules).</summary>
    [Test] procedure Tolerant_FourRules;
    /// <summary>Tolerant mapping forms are not errors (exit 0).</summary>
    [Test] procedure Tolerant_NotErrors;
    /// <summary>A bare #mapping Name keeps its name.</summary>
    [Test] procedure Tolerant_BareName;
    /// <summary>#when with no arrow keeps its condition.</summary>
    [Test] procedure Tolerant_WhenNoArrow;
    /// <summary>A generic target stays one entry.</summary>
    [Test] procedure Generic_OneEntry;
    /// <summary>A generic target + sibling splits at the top-level comma only.</summary>
    [Test] procedure Generic_TopLevelSplit;
    /// <summary>An undeclared #apply exits 1.</summary>
    [Test] procedure Undeclared_Exit1;
    /// <summary>An undeclared #apply names the mapping.</summary>
    [Test] procedure Undeclared_NamesMapping;
    /// <summary>An undeclared #apply says what is wrong on the first stdout line.</summary>
    [Test] procedure Undeclared_FirstLine;
    /// <summary>Control: a declared #apply exits 0.</summary>
    [Test] procedure Declared_ControlExit0;
    /// <summary>R27a: a From-only #convert exits 1 with the no-To message.</summary>
    [Test] procedure R27a_ConvertFromOnly;
    /// <summary>R27b: no "TButton ->" anywhere in the output.</summary>
    [Test] procedure R27b_NoDanglingArrow;
    /// <summary>R27c: --print-parsed shows From as TButton, never "TButton ->".</summary>
    [Test] procedure R27c_ParsedFromIsTButton;
    /// <summary>R27d: a #useswap with no New exits 1 with the no-replacement message.</summary>
    [Test] procedure R27d_UseswapNoNew;
    /// <summary>R27e: no "OldU ->" anywhere in the output.</summary>
    [Test] procedure R27e_NoUseswapArrow;
    /// <summary>R27f: control, a normal #convert and #useswap parse unchanged (exit 0).</summary>
    [Test] procedure R27f_NormalControl;
    /// <summary>R27g: a From-only #migrate keeps Old as Foo, never "Foo ->".</summary>
    [Test] procedure R27g_MigrateFromOnly;
    /// <summary>R27h: control, #migrate Foo -> Bar parses unchanged.</summary>
    [Test] procedure R27h_MigrateControl;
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

procedure TDLT2d3ConvertRulesTest.Has(const pKey, pPattern: string);
begin
  Assert.IsTrue(TDA.Rx(StdOut(pKey), pPattern), 'no match for /' + pPattern + '/ in: ' + Both(pKey));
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

procedure TDLT2d3ConvertRulesTest.Parsed_ExitsZero;
begin
  Assert.AreEqual(0, Code('all'), Both('all'));
end;

procedure TDLT2d3ConvertRulesTest.Parsed_TenRules;
begin
  Has('all', 'parsed 10 rule');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_Unuse;
begin
  Has('all', 'unuse.*BDE');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_RemoveProp;
begin
  Has('all', 'remove.*SessionName');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_RemoveDfmOnly;
begin
  Has('all', 'remove.*Origin');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_Migrate;
begin
  Has('all', 'migrate.*TFDTable');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_Convert;
begin
  Has('all', 'convert.*TTable.*TFDTable');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_Link;
begin
  Has('all', 'link.*Name.*Inner\.Shade');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_Default;
begin
  Has('all', 'default.*Name');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_Note;
begin
  Has('all', 'note');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_Ignore;
begin
  Has('all', 'ignore.*TabOrder');
end;

procedure TDLT2d3ConvertRulesTest.Parsed_PcreHatch;
begin
  Has('all', 'pcre.*FindThis.*ReplaceThat');
end;

procedure TDLT2d3ConvertRulesTest.Units_ExitsZero;
begin
  Assert.AreEqual(0, Code('units'), Both('units'));
end;

procedure TDLT2d3ConvertRulesTest.Units_ThreeRules;
begin
  Has('units', 'parsed 3 rule');
end;

procedure TDLT2d3ConvertRulesTest.Units_UseRule;
begin
  Has('units', 'use imcFOLDERS');
end;

procedure TDLT2d3ConvertRulesTest.Units_UseswapRule;
begin
  Has('units', 'useswap FOLDERDEF');
end;

procedure TDLT2d3ConvertRulesTest.Units_UseswapMulti;
begin
  Has('units', 'cxGridDBTableView');
end;

procedure TDLT2d3ConvertRulesTest.Index_ExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit');
end;

procedure TDLT2d3ConvertRulesTest.Good_ExitsZero;
begin
  Assert.AreEqual(0, Code('good'), Both('good'));
end;

procedure TDLT2d3ConvertRulesTest.Good_PrintsOk;
begin
  Has('good', 'OK');
end;

procedure TDLT2d3ConvertRulesTest.Bad_Exit1;
begin
  Assert.AreEqual(1, Code('bad'), Both('bad'));
end;

procedure TDLT2d3ConvertRulesTest.Bad_NamesBogusPath;
begin
  Has('bad', 'Bogus\.Path');
end;

procedure TDLT2d3ConvertRulesTest.Stub_Tolerated;
begin
  Assert.AreEqual(0, Code('stub'), Both('stub'));
end;

procedure TDLT2d3ConvertRulesTest.Unknown_Exit1;
begin
  Assert.AreEqual(1, Code('unk'), Both('unk'));
end;

procedure TDLT2d3ConvertRulesTest.Mapping_ParseExit0;
begin
  Assert.AreEqual(0, Code('mapxyz'), Both('mapxyz'));
end;

procedure TDLT2d3ConvertRulesTest.Mapping_NotUnknown;
begin
  Assert.IsFalse(TDA.Rx(StdOut('mapxyz'), 'unknown directive: #mapping'), 'a #mapping line was reported unknown: ' + StdOut('mapxyz'));
end;

procedure TDLT2d3ConvertRulesTest.Apply_NotUnknown;
begin
  Assert.IsFalse(TDA.Rx(StdOut('mapxyz'), 'unknown directive: #apply'), 'an #apply line was reported unknown: ' + StdOut('mapxyz'));
end;

procedure TDLT2d3ConvertRulesTest.Mapping_ConvertAlongside;
begin
  Has('mapxyz', 'TXYZToggleButton');
end;

procedure TDLT2d3ConvertRulesTest.NoRules_Exit2;
begin
  Assert.AreEqual(2, Code('norules'), Both('norules'));
end;

procedure TDLT2d3ConvertRulesTest.Repro_SixRules;
begin
  Has('repro', 'parsed 6 rule\(s\)');
end;

procedure TDLT2d3ConvertRulesTest.Repro_FromTo;
begin
  Has('repro', 'mapping FontStyleMap from Vcl\.Graphics\.TFontStyle to Vcl\.Graphics\.TFont');
end;

procedure TDLT2d3ConvertRulesTest.Repro_WhenKeepsSet;
begin
  Has('repro', 'mapping FontStyleMap #when Style = fsBold -> Height = 12');
end;

procedure TDLT2d3ConvertRulesTest.Repro_ElseKeepsSet;
begin
  Has('repro', 'mapping FontStyleMap #else -> Height = 8');
end;

procedure TDLT2d3ConvertRulesTest.Repro_ApplyOwnRule;
begin
  Has('repro', 'apply FontStyleMap');
end;

procedure TDLT2d3ConvertRulesTest.Tolerant_FourRules;
begin
  Has('tol', 'parsed 4 rule\(s\)');
end;

procedure TDLT2d3ConvertRulesTest.Tolerant_NotErrors;
begin
  Assert.AreEqual(0, Code('tol'), Both('tol'));
end;

procedure TDLT2d3ConvertRulesTest.Tolerant_BareName;
begin
  Has('tol', 'mapping BareName');
end;

procedure TDLT2d3ConvertRulesTest.Tolerant_WhenNoArrow;
begin
  Has('tol', 'mapping NoArrow #when Style = fsBold');
end;

procedure TDLT2d3ConvertRulesTest.Generic_OneEntry;
begin
  Has('gen', 'mapping G1 from U\.TEnum to U\.TList<A,B>(\r|\n|$)');
end;

procedure TDLT2d3ConvertRulesTest.Generic_TopLevelSplit;
begin
  Has('gen', 'mapping G2 from U\.TEnum to U\.TList<A,B>, U\.TOther');
end;

procedure TDLT2d3ConvertRulesTest.Undeclared_Exit1;
begin
  Assert.AreEqual(1, Code('undec'), Both('undec'));
end;

procedure TDLT2d3ConvertRulesTest.Undeclared_NamesMapping;
begin
  Assert.IsTrue(TDA.Rx(Both('undec'), 'Nope'), 'the message does not name the mapping: ' + Both('undec'));
end;

procedure TDLT2d3ConvertRulesTest.Undeclared_FirstLine;
begin
  var First: string:= '';
    for var L: string in StdOut('undec').Replace(#13#10, #10).Split([#10]) do
      if L.Trim <> '' then
      begin
        First:= L;
        Break;
      end;
    Assert.IsTrue(TDA.Rx(First, 'undeclared mapping'), 'first stdout line: ' + First);
end;

procedure TDLT2d3ConvertRulesTest.Declared_ControlExit0;
begin
  Assert.AreEqual(0, Code('dec'), Both('dec'));
end;

procedure TDLT2d3ConvertRulesTest.R27a_ConvertFromOnly;
begin
  Assert.IsTrue((Code('fo') = 1) and TDA.Rx(StdOut('fo'), '(?m)^line 1: #convert TButton has no To type\r?$'), 'exit=' + Code('fo').ToString + '; out=' + StdOut('fo'));
end;

procedure TDLT2d3ConvertRulesTest.R27b_NoDanglingArrow;
begin
  Assert.IsFalse(TDA.Rx(StdOut('fo'), 'TButton ->'), 'dangling arrow in: ' + StdOut('fo'));
end;

procedure TDLT2d3ConvertRulesTest.R27c_ParsedFromIsTButton;
begin
  Assert.IsFalse(TDA.Rx(StdOut('foParsed'), 'TButton ->\s*->'), 'doubled arrow in: ' + StdOut('foParsed'));
end;

procedure TDLT2d3ConvertRulesTest.R27d_UseswapNoNew;
begin
  Assert.IsTrue((Code('us') = 1) and TDA.Rx(StdOut('us'), '(?m)^line 1: #useswap OldU has no replacement unit\r?$'), 'exit=' + Code('us').ToString + '; out=' + StdOut('us'));
end;

procedure TDLT2d3ConvertRulesTest.R27e_NoUseswapArrow;
begin
  Assert.IsFalse(TDA.Rx(StdOut('us'), 'OldU ->'), 'dangling arrow in: ' + StdOut('us'));
end;

procedure TDLT2d3ConvertRulesTest.R27f_NormalControl;
begin
  Assert.IsTrue((Code('ok') = 0) and TDA.Rx(StdOut('ok'), '(?m)^line 1: convert A -> B\r?$') and TDA.Rx(StdOut('ok'), '(?m)^line 3: useswap OldU -> NewU\s*$'), 'exit=' + Code('ok').ToString + '; out=' + StdOut('ok'));
end;

procedure TDLT2d3ConvertRulesTest.R27g_MigrateFromOnly;
begin
  Assert.IsTrue(TDA.Rx(StdOut('mi'), '(?m)^line 1: migrate Foo -> \s*$') and not TDA.Rx(StdOut('mi'), 'Foo ->\s*->'), 'From-only #migrate: ' + StdOut('mi'));
end;

procedure TDLT2d3ConvertRulesTest.R27h_MigrateControl;
begin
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
