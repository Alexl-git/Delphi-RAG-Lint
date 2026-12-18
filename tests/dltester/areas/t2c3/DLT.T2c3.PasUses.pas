unit DLT.T2c3.PasUses;

/// <summary>`convert-apply` pas_uses[]: what the unit's .pas still uses that the conversion map does
/// not cover -- member rows per converted instance (mapped, cast-refused, same-name, unmapped,
/// not-rewritten), global-dangling rows, the text summary, --apply parity, the unit-scope class
/// resolution (VCL vs FMX TLabel) and the info capabilities.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_pas_uses.ps1 (41 checks -> 41 tests, same
/// fixtures (fixtures\pas_uses plus inline text), same engine arguments, same assertions; the
/// runner reads stdout only (2&gt;$null), so does the twin). The runs happen once in SetupFixture, in
/// the runner's order (A1 applies to F1Form last). Category t2c3.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>One recorded engine run: exit code, stdout, parsed JSON (nil when none; owned by the fixture).</summary>
  TDLPasUsesRun = record
    /// <summary>Exit code of the verb.</summary>
    Code: Integer;
    /// <summary>Standard output text.</summary>
    Out: string;
    /// <summary>Parsed JSON document or nil.</summary>
    J: TJSONValue;
  end;

  /// <summary>run_convert_apply_pas_uses.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3PasUsesTest = class
  strict private
    FWork: string;
    FDb: string;
    FOwn: TObjectList<TJSONValue>;
    FIndexed: Boolean;
    FR: TDLPasUsesRun;
    FR2: TDLPasUsesRun;
    FXo: string;
    FXJ: TJSONValue;
    FE: TDLPasUsesRun;
    FN: TDLPasUsesRun;
    FT: TDLPasUsesRun;
    FT0: TDLPasUsesRun;
    FR3: TDLPasUsesRun;
    FT3: TDLPasUsesRun;
    FA: TDLPasUsesRun;
    FC0: string;
    FCVcl: TDLPasUsesRun;
    FCOrder: TDLPasUsesRun;
    FCFmx: TDLPasUsesRun;
    FCNone: TDLPasUsesRun;
    FCNoneTxt: string;
    FCNoneQ: TDLPasUsesRun;
    FCVcl2: TDLPasUsesRun;
    FInfo: TJSONValue;
    function P(const pName: string): string;
    function Own(pJ: TJSONValue): TJSONValue;
    function Conv(const pUnit, pRules: string; const pExtra: array of string; pJson: Boolean): TDLPasUsesRun;
    function J(const pUnit, pRules: string; const pExtra: array of string): TDLPasUsesRun;
    function CRun(const pUnit, pRules: string): TDLPasUsesRun;
    procedure CForm(const pName, pUses: string);
  public
    /// <summary>Builds the fixtures and indexes them, then performs every engine run of the runner once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture PROJECT index was built.</summary>
    [Test] procedure V_ProjectIndexBuilt;
    /// <summary>S0: apply/1 carries pas_uses[] (an array) and the run converts.</summary>
    [Test] procedure S0_PasUsesArrayAndConverts;
    /// <summary>M1: mapped pic1.Caption row.</summary>
    [Test] procedure M1_MappedCaption;
    /// <summary>M2: cast-refused pic1.Picture row.</summary>
    [Test] procedure M2_CastRefusedPicture;
    /// <summary>M2b: the access-site refusal is in items[].</summary>
    [Test] procedure M2b_CastRefusalInItems;
    /// <summary>M3: same-name ancestor-declared Tag2.</summary>
    [Test] procedure M3_SameNameAncestorTag2;
    /// <summary>M4: same-name method call with arguments.</summary>
    [Test] procedure M4_SameNameRefresh;
    /// <summary>M5: unmapped DoOld with exact lines.</summary>
    [Test] procedure M5_UnmappedDoOld;
    /// <summary>M6: unmapped OldOnly on an assignment right side.</summary>
    [Test] procedure M6_UnmappedOldOnly;
    /// <summary>M7: unmapped event OnPaint.</summary>
    [Test] procedure M7_UnmappedEvent;
    /// <summary>M8: unmapped member of an intermediate ancestor.</summary>
    [Test] procedure M8_UnmappedMidOnly;
    /// <summary>G1: global-dangling routine OldGlobal.</summary>
    [Test] procedure G1_GlobalDanglingRoutine;
    /// <summary>G2: global-dangling const OLD_MAX.</summary>
    [Test] procedure G2_GlobalDanglingConst;
    /// <summary>G3: the same names are the remove row's needed_by.</summary>
    [Test] procedure G3_NeededByAgrees;
    /// <summary>N1: exactly 11 rows and no row for Data.</summary>
    [Test] procedure N1_ElevenRowsNoData;
    /// <summary>V2: typed const visibility is empty.</summary>
    [Test] procedure V2_TypedConstVisibilityEmpty;
    /// <summary>D1: discrimination: without the #link Caption is same-name.</summary>
    [Test] procedure D1_NoLinkSameName;
    /// <summary>X1: an ancestor declared in another --db.</summary>
    [Test] procedure X1_AncestorInOtherDb;
    /// <summary>E1: positive control: an empty pas_uses array.</summary>
    [Test] procedure E1_EmptyArrayControl;
    /// <summary>R1: --no-reconcile-uses keeps member rows, drops global rows.</summary>
    [Test] procedure R1_NoReconcileUses;
    /// <summary>T1: the text summary line.</summary>
    [Test] procedure T1_TextSummaryLine;
    /// <summary>T2: each unmapped member listed with its lines.</summary>
    [Test] procedure T2_TextUnmappedLines;
    /// <summary>T3: no pas uses line when there are none.</summary>
    [Test] procedure T3_TextNoLineWhenEmpty;
    /// <summary>W1: not-rewritten Caption (dotted To path).</summary>
    [Test] procedure W1_NotRewrittenCaption;
    /// <summary>W2: not-rewritten Picture (dotted From path).</summary>
    [Test] procedure W2_NotRewrittenPicture;
    /// <summary>W3: no access-site-rewritten item.</summary>
    [Test] procedure W3_NoAccessSiteEdit;
    /// <summary>W4: text summary counts and lists not-rewritten.</summary>
    [Test] procedure W4_TextNotRewritten;
    /// <summary>A1: --apply reports the dry run's rows.</summary>
    [Test] procedure A1_ApplyEqualsDryRun;
    /// <summary>C0: premise: the library holds both TLabels, FMX first.</summary>
    [Test] procedure C0_PremiseBothTLabels;
    /// <summary>C1: uses Vcl.StdCtrls: WordWrap declared in Vcl.StdCtrls / TCustomLabel.</summary>
    [Test] procedure C1_VclWordWrap;
    /// <summary>C2: Layout gets its real kind and declarer.</summary>
    [Test] procedure C2_VclLayout;
    /// <summary>C3: a member no class declares says member-not-found.</summary>
    [Test] procedure C3_GhostMemberNotFound;
    /// <summary>C4: the last uses entry declaring it wins.</summary>
    [Test] procedure C4_UsesOrderLastWins;
    /// <summary>C5: positive control: FMX unit scope gives the FMX TLabel.</summary>
    [Test] procedure C5_FmxControl;
    /// <summary>C6: Layout is member-not-found under FMX.</summary>
    [Test] procedure C6_FmxLayoutNotFound;
    /// <summary>C7: owner ruling 2026-10-11: inferred VCL.</summary>
    [Test] procedure C7_InferredVcl;
    /// <summary>C8: text warning names the inference and the line to paste.</summary>
    [Test] procedure C8_TextInferenceWarning;
    /// <summary>C9: the book's own qualification settles the scope.</summary>
    [Test] procedure C9_QualifiedBook;
    /// <summary>C10: every member row carries a resolution.</summary>
    [Test] procedure C10_EveryRowResolution;
    /// <summary>K: info capabilities.pas_uses is true.</summary>
    [Test] procedure K_InfoPasUses;
    /// <summary>K2: info capabilities.pas_uses_resolution is true.</summary>
    [Test] procedure K2_InfoPasUsesResolution;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Defaults,
  System.Types,
  System.Classes,
  DLT.Engine,
  DLT.T2c3.Common,
  DLT.WorkDir;

const
  SET_NAME = 'pas_uses';

/// Number of elements of the node at a path, PowerShell @(x).Count: array -> Count, missing/null -> 0, scalar/object -> 1.
function ACount(pRoot: TJSONValue; const pPath: string): Integer;
begin
  var V: TJSONValue:= TCA.Node(pRoot, pPath);
  if (V = nil) or (V is TJSONNull) then
    Result:= 0
  else if V is TJSONArray then
    Result:= TJSONArray(V).Count
  else
    Result:= 1;
end;

/// True when the member exists, is not null and its text equals the value (PowerShell -eq, null is not '').
function Eq(pRoot: TJSONValue; const pPath, pValue: string): Boolean;
begin
  var V: TJSONValue:= TCA.Node(pRoot, pPath);
  Result:= (V <> nil) and (V is not TJSONNull) and (TCA.Str(pRoot, pPath) = pValue);
end;

/// All name/value pairs of pPairs hold (Eq); a nil row fails.
function Has(pRow: TJSONValue; const pPairs: array of string): Boolean;
begin
  Result:= pRow <> nil;
  var I: Integer:= 0;
  while Result and (I < Length(pPairs)) do
  begin
    Result:= Eq(pRow, pPairs[I], pPairs[I + 1]);
    Inc(I, 2);
  end;
end;

/// The first pas_uses element with the instance and member; nil when none.
function RowOf(pJ: TJSONValue; const pInst, pMember: string): TJSONValue;
begin
  Result:= nil;
  var V: TJSONValue:= TCA.Node(pJ, 'pas_uses');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (TCA.Str(E, 'instance') = pInst) and (TCA.Str(E, 'member') = pMember) then
        Exit(E);
end;

/// The lines of a row joined by ',' ; '<none>' for no row.
function LinesOf(pRow: TJSONValue): string;
begin
  if pRow = nil then
    Exit('<none>');
  Result:= '';
  var V: TJSONValue:= TCA.Node(pRow, 'lines');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + (if Result = '' then '' else ',') + E.Value
  else if (V <> nil) and (V is not TJSONNull) then
    Result:= V.Value;
end;

function Show(pRow: TJSONValue): string;
begin
  Result:= if pRow = nil then '<no row>' else pRow.ToJSON;
end;

/// Number of elements of an array whose member equals a value.
function CountWhere(pRoot: TJSONValue; const pArray, pMember, pValue: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= TCA.Node(pRoot, pArray);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if TCA.Str(E, pMember) = pValue then
        Inc(Result);
end;

/// Member values of every pas_uses row as 'instance.member=status', for failure messages.
function RowList(pJ: TJSONValue): string;
begin
  Result:= '';
  var V: TJSONValue:= TCA.Node(pJ, 'pas_uses');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + TCA.Str(E, 'instance') + '.' + TCA.Str(E, 'member') + '=' + TCA.Str(E, 'status') + ' ';
end;

/// Text of lines joined with LF, one trailing LF each.
function Lns(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #10;
end;

/// A declaration that is Vcl.StdCtrls / TCustomLabel, resolved, of the given kind, with no candidates.
function IsVcl(pRow: TJSONValue; const pKind: string): Boolean;
begin
  Result:= Has(pRow, ['resolution', 'resolved', 'declaring_unit', 'Vcl.StdCtrls', 'declared_in', 'TCustomLabel', 'kind', pKind])
    and (ACount(pRow, 'candidates') = 0);
end;

function TDLT2c3PasUsesTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TDLT2c3PasUsesTest.Own(pJ: TJSONValue): TJSONValue;
begin
  Result:= pJ;
  if pJ <> nil then
    FOwn.Add(pJ);
end;

function TDLT2c3PasUsesTest.Conv(const pUnit, pRules: string; const pExtra: array of string; pJson: Boolean): TDLPasUsesRun;
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', P(pUnit), '--rules', P(pRules), '--db', FDb, '--castlib', P('fx.castlib')];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TCA.Run(Args, FWork);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.J:= if pJson then Own(TCA.Json(R.StdOut)) else nil;
end;

function TDLT2c3PasUsesTest.J(const pUnit, pRules: string; const pExtra: array of string): TDLPasUsesRun;
begin
  var Args: TArray<string>:= ['--format', 'json'];
  for var E: string in pExtra do
    Args:= Args + [E];
  Result:= Conv(pUnit, pRules, Args, True);
end;

function TDLT2c3PasUsesTest.CRun(const pUnit, pRules: string): TDLPasUsesRun;
begin
  var R: TDLRunResult:= TCA.Run(['convert-apply', '--unit', P('capp\' + pUnit + '.pas'), '--rules', P(pRules), '--db', P('capp.sqlite'),
    '--db', P('clib.sqlite'), '--format', 'json'], FWork);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.J:= Own(TCA.Json(R.StdOut));
end;

procedure TDLT2c3PasUsesTest.CForm(const pName, pUses: string);
begin
  TCA.Write(P('capp\' + pName + '.pas'), 'unit ' + pName + ';'#10#10'interface'#10#10 + pUses + #10#10'type'#10'  T' + pName + ' = class'#10 +
    '    Label1: TLabel;'#10'    procedure Run;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'procedure T' + pName + '.Run;'#10'begin'#10 +
    '  Label1.Layout := tlCenter;'#10'  Label1.WordWrap := True;'#10'  Label1.Ghost;'#10'end;'#10#10'end.'#10);
  TCA.Write(P('capp\' + pName + '.dfm'), 'object ' + pName + ': T' + pName + #10'  object Label1: TLabel'#10'  end'#10'end'#10);
end;

procedure TDLT2c3PasUsesTest.SetupFixture;
begin
  FOwn:= TObjectList<TJSONValue>.Create(True);
  FWork:= TDLWorkDir.New('t2c3-pasuses');
  TCA.Put(FWork, SET_NAME, ['LibBase.pas', 'LibOld.pas', 'LibNew.pas', 'F1Form.pas', 'E0Form.pas']);
  TCA.Write(P('F1Form.dfm'), 'object F1Form: TF1Form'#10'  object pic1: TPicOld'#10'    Caption = ''p'''#10'  end'#10'end'#10);
  TCA.Write(P('E0Form.dfm'), 'object E0Form: TE0Form'#10'  object pic1: TPicOld'#10'    Caption = ''p'''#10'  end'#10'end'#10);
  TCA.Write(P('P.dpr'), 'program P;'#10#10'uses'#10'  LibBase, LibOld, LibNew, F1Form, E0Form;'#10#10'begin'#10'end.'#10);
  TCA.Write(P('p.rules'), '#convert TPicOld -> TPicNew'#10'#link Caption <- Caption'#10'#link Glyph <- Picture : CastA'#10'#unuse LibOld'#10);
  TCA.Write(P('p2.rules'), '#convert TPicOld -> TPicNew'#10'#link Glyph <- Picture : CastA'#10'#unuse LibOld'#10);
  TCA.Write(P('p3.rules'), '#convert TPicOld -> TPicNew'#10'#link Glyph.Data <- Caption'#10'#link Caption <- Picture.Data'#10);
  TCA.Write(P('fx.castlib'), 'cast CastA'#10'  accepts TSrcPic'#10'  yields  TDstGlyph'#10'  pas     ''{dst}.Assign({src});'''#10'end'#10);

  FDb:= P('fx.sqlite');
  TCA.Run(['index', '--project', P('P.dpr'), '--db', FDb], FWork);
  FIndexed:= TFile.Exists(FDb);

  // dry run
  FR:= J('F1Form.pas', 'p.rules', []);
  FR2:= J('F1Form.pas', 'p2.rules', []);

  // an ancestor in ANOTHER --db
  TDirectory.CreateDirectory(P('xlib'));
  TDirectory.CreateDirectory(P('xapp'));
  TCA.Write(P('xlib\LibX.pas'), Lns(['unit LibX;', '', 'interface', '', 'type', '  TXRoot = class', '  private', '    FXTag: Integer;', '  public',
    '    property XTag: Integer read FXTag write FXTag;', '  end;', '', 'implementation', '', 'end.']));
  TCA.Write(P('xapp\AppOld.pas'), Lns(['unit AppOld;', '', 'interface', '', 'uses', '  LibX;', '', 'type', '  TAOld = class(TXRoot)', '  public',
    '    procedure OldOnly;', '  end;', '', '  TANew = class(TXRoot)', '  end;', '', 'implementation', '', 'procedure TAOld.OldOnly;', 'begin', 'end;', '', 'end.']));
  TCA.Write(P('xapp\AF.pas'), Lns(['unit AF;', '', 'interface', '', 'uses', '  LibX, AppOld;', '', 'type', '  TAF = class(TXRoot)', '    a1: TAOld;',
    '    procedure Run;', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'procedure TAF.Run;', 'begin', '  a1.XTag := 1;', '  a1.OldOnly;', 'end;', '', 'end.']));
  TCA.Write(P('xapp\AF.dfm'), Lns(['object AF: TAF', '  object a1: TAOld', '  end', 'end']));
  TCA.Write(P('xapp\P.dpr'), Lns(['program P;', '', 'uses', '  AppOld, AF;', '', 'begin', 'end.']));
  TCA.Write(P('x.rules'), '#convert TAOld -> TANew'#10);
  TCA.Run(['index', P('xlib'), '--db', P('xlib.sqlite')], FWork);
  TCA.Run(['index', '--project', P('xapp\P.dpr'), '--db', P('xapp.sqlite')], FWork);
  var XR: TDLRunResult:= TCA.Run(['convert-apply', '--unit', P('xapp\AF.pas'), '--rules', P('x.rules'), '--db', P('xapp.sqlite'),
    '--db', P('xlib.sqlite'), '--format', 'json'], FWork);
  FXo:= XR.StdOut;
  FXJ:= Own(TCA.Json(FXo));

  // positive control: a converted unit whose code uses nothing
  FE:= J('E0Form.pas', 'p.rules', []);
  // --no-reconcile-uses
  FN:= J('F1Form.pas', 'p.rules', ['--no-reconcile-uses']);
  // text mode
  FT:= Conv('F1Form.pas', 'p.rules', [], False);
  FT0:= Conv('E0Form.pas', 'p.rules', [], False);
  // not-rewritten
  FR3:= J('F1Form.pas', 'p3.rules', []);
  FT3:= Conv('F1Form.pas', 'p3.rules', [], False);
  // --apply
  FA:= J('F1Form.pas', 'p.rules', ['--apply', '--no-backup', '--no-reindex']);

  // same-named classes: the From class comes through the unit's scope
  TDirectory.CreateDirectory(P('clib'));
  TDirectory.CreateDirectory(P('capp'));
  TCA.Write(P('clib\FMX.StdCtrls.pas'), Lns(['unit FMX.StdCtrls;', '', 'interface', '', 'type', '  TLabel = class', '  private', '    FWordWrap: Boolean;',
    '  public', '    property WordWrap: Boolean read FWordWrap write FWordWrap;', '  end;', '', 'implementation', '', 'end.']));
  TCA.Write(P('clib\Vcl.StdCtrls.pas'), Lns(['unit Vcl.StdCtrls;', '', 'interface', '', 'type', '  TTextLayout = (tlTop, tlCenter, tlBottom);', '',
    '  TCustomLabel = class', '  private', '    FLayout: TTextLayout;', '    FWordWrap: Boolean;', '  public',
    '    property Layout: TTextLayout read FLayout write FLayout;', '    property WordWrap: Boolean read FWordWrap write FWordWrap;', '  end;', '',
    '  TLabel = class(TCustomLabel)', '  end;', '', '  TStaticText = class', '  end;', '', 'implementation', '', 'end.']));
  CForm('CVcl', 'uses'#10'  Vcl.StdCtrls;');
  CForm('COrder', 'uses'#10'  Vcl.StdCtrls, FMX.StdCtrls,'#10'  Vcl.StdCtrls;');
  CForm('CFmx', 'uses'#10'  FMX.StdCtrls;');
  CForm('CNone', 'uses'#10'  CVcl;');
  TCA.Write(P('capp\P.dpr'), 'program P;'#10#10'uses'#10'  CVcl, COrder, CFmx, CNone;'#10#10'begin'#10'end.'#10);
  TCA.Write(P('c.rules'), '#convert TLabel -> TStaticText'#10);
  TCA.Write(P('cq.rules'), '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText'#10);
  TCA.Run(['index', P('clib'), '--db', P('clib.sqlite')], FWork);
  TCA.Run(['index', '--project', P('capp\P.dpr'), '--db', P('capp.sqlite')], FWork);
  FC0:= TCA.Run(['sql', '--db', P('clib.sqlite'), '--query', 'select qualified_name from symbols where name = ''TLabel'' and kind = ''class'' order by id'], FWork).StdOut;
  FCVcl:= CRun('CVcl', 'c.rules');
  FCOrder:= CRun('COrder', 'c.rules');
  FCFmx:= CRun('CFmx', 'c.rules');
  FCNone:= CRun('CNone', 'c.rules');
  FCNoneTxt:= TCA.Run(['convert-apply', '--unit', P('capp\CNone.pas'), '--rules', P('c.rules'), '--db', P('capp.sqlite'),
    '--db', P('clib.sqlite')], FWork).StdOut;
  FCNoneQ:= CRun('CNone', 'cq.rules');
  FCVcl2:= CRun('CVcl', 'c.rules');

  // capability
  FInfo:= Own(TCA.Json(TCA.Run(['info', '--json'], FWork).StdOut));
end;

procedure TDLT2c3PasUsesTest.TearDownFixture;
begin
  FOwn.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3PasUsesTest.V_ProjectIndexBuilt;
begin
  Assert.IsTrue(FIndexed, 'the fixture PROJECT index was built');
end;

procedure TDLT2c3PasUsesTest.S0_PasUsesArrayAndConverts;
begin
  Assert.IsTrue((FR.Code = 0) and (FR.J <> nil) and (TCA.Node(FR.J, 'pas_uses') is TJSONArray) and (ACount(FR.J, 'converted') = 1), FR.Out);
end;

procedure TDLT2c3PasUsesTest.M1_MappedCaption;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'Caption');
  Assert.IsTrue(Has(X, ['status', 'mapped', 'kind', 'property', 'visibility', 'published', 'declared_in', 'TPicOld', 'declaring_unit', 'LibOld',
    'count', '1', 'from_type', 'TPicOld', 'to_type', 'TPicNew']) and (LinesOf(X) = '22'), Show(X));
end;

procedure TDLT2c3PasUsesTest.M2_CastRefusedPicture;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'Picture');
  Assert.IsTrue(Has(X, ['status', 'cast-refused', 'kind', 'property']) and (LinesOf(X) = '23'), Show(X));
end;

procedure TDLT2c3PasUsesTest.M2b_CastRefusalInItems;
begin
  var N: Integer:= 0;
  var V: TJSONValue:= TCA.Node(FR.J, 'items');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (TCA.Str(E, 'kind') = 'cast-not-applied') and (TCA.Str(E, 'line') = '23') then
        Inc(N);
  Assert.AreEqual(1, N, TCA.Join(TCA.Pluck(FR.J, 'items', 'kind'), ','));
end;

procedure TDLT2c3PasUsesTest.M3_SameNameAncestorTag2;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'Tag2');
  Assert.IsTrue(Has(X, ['status', 'same-name', 'kind', 'property', 'declared_in', 'TPicBase', 'declaring_unit', 'LibBase']) and (LinesOf(X) = '24'), Show(X));
end;

procedure TDLT2c3PasUsesTest.M4_SameNameRefresh;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'Refresh');
  Assert.IsTrue(Has(X, ['status', 'same-name', 'kind', 'method', 'visibility', 'public', 'declared_in', 'TPicBase']) and (LinesOf(X) = '25'), Show(X));
end;

procedure TDLT2c3PasUsesTest.M5_UnmappedDoOld;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'DoOld');
  Assert.IsTrue(Has(X, ['status', 'unmapped', 'kind', 'method', 'visibility', 'public', 'declared_in', 'TPicOld', 'declaring_unit', 'LibOld',
    'count', '2']) and (LinesOf(X) = '26,28'), Show(X));
end;

procedure TDLT2c3PasUsesTest.M6_UnmappedOldOnly;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'OldOnly');
  Assert.IsTrue(Has(X, ['status', 'unmapped', 'kind', 'method']) and (LinesOf(X) = '27'), Show(X));
end;

procedure TDLT2c3PasUsesTest.M7_UnmappedEvent;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'OnPaint');
  Assert.IsTrue(Has(X, ['status', 'unmapped', 'kind', 'event']) and (LinesOf(X) = '30'), Show(X));
end;

procedure TDLT2c3PasUsesTest.M8_UnmappedMidOnly;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'MidOnly');
  Assert.IsTrue(Has(X, ['status', 'unmapped', 'declared_in', 'TOldMid', 'declaring_unit', 'LibOld']) and (LinesOf(X) = '31'), Show(X));
end;

procedure TDLT2c3PasUsesTest.G1_GlobalDanglingRoutine;
begin
  var X: TJSONValue:= RowOf(FR.J, '', 'OldGlobal');
  Assert.IsTrue(Has(X, ['status', 'global-dangling', 'kind', 'routine', 'declaring_unit', 'LibOld', 'from_type', '']) and (LinesOf(X) = '29'), Show(X));
end;

procedure TDLT2c3PasUsesTest.G2_GlobalDanglingConst;
begin
  var X: TJSONValue:= RowOf(FR.J, '', 'OLD_MAX');
  Assert.IsTrue(Has(X, ['status', 'global-dangling', 'kind', 'const']) and (LinesOf(X) = '26'), Show(X));
end;

procedure TDLT2c3PasUsesTest.G3_NeededByAgrees;
begin
  var Names: TArray<string>:= nil;
  var V: TJSONValue:= TCA.Node(FR.J, 'uses');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (TCA.Str(E, 'action') = 'remove') and (TCA.Str(E, 'unit') = 'LibOld') then
      begin
        Names:= TCA.Pluck(E, 'needed_by', 'name');
        Break;
      end;
  TArray.Sort<string>(Names, TComparer<string>.Construct(
    function(const A, B: string): Integer
    begin
      Result:= AnsiCompareText(A, B);
    end));
  Assert.AreEqual('OLD_MAX,OldGlobal', TCA.Join(Names, ','), if V = nil then 'no "uses" node: ' + FR.Out else V.ToJSON);
end;

procedure TDLT2c3PasUsesTest.N1_ElevenRowsNoData;
begin
  Assert.IsTrue((ACount(FR.J, 'pas_uses') = 11) and (RowOf(FR.J, 'pic1', 'Data') = nil), RowList(FR.J));  // dl:ok magic-literal@d86a -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3PasUsesTest.V2_TypedConstVisibilityEmpty;
begin
  var X: TJSONValue:= RowOf(FR.J, 'pic1', 'TypedK');
  Assert.IsTrue(Has(X, ['kind', 'const']) and (TCA.Str(X, 'visibility') = ''), Show(X));
end;

procedure TDLT2c3PasUsesTest.D1_NoLinkSameName;
begin
  var X: TJSONValue:= RowOf(FR2.J, 'pic1', 'Caption');
  Assert.IsTrue(Has(X, ['status', 'same-name']), Show(X));
end;

procedure TDLT2c3PasUsesTest.X1_AncestorInOtherDb;
begin
  var X: TJSONValue:= RowOf(FXJ, 'a1', 'XTag');
  Assert.IsTrue(Has(X, ['status', 'same-name', 'declared_in', 'TXRoot', 'declaring_unit', 'LibX', 'kind', 'property']) and (LinesOf(X) = '20'), FXo);
end;

procedure TDLT2c3PasUsesTest.E1_EmptyArrayControl;
begin
  Assert.IsTrue((FE.Code = 0) and (ACount(FE.J, 'converted') = 1) and (TCA.Node(FE.J, 'pas_uses') is TJSONArray) and (ACount(FE.J, 'pas_uses') = 0), FE.Out);
end;

procedure TDLT2c3PasUsesTest.R1_NoReconcileUses;
begin
  Assert.IsTrue((ACount(FN.J, 'pas_uses') = 9) and (CountWhere(FN.J, 'pas_uses', 'status', 'global-dangling') = 0), RowList(FN.J));  // dl:ok magic-literal@a5d6 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3PasUsesTest.T1_TextSummaryLine;
begin
  Assert.IsTrue(TCA.Rx(FT.Out, '(?m)^pas uses: 5 unmapped, 2 global-dangling, 2 same-name, 1 mapped, 1 cast-refused, 0 not-rewritten\s*$'), FT.Out);
end;

procedure TDLT2c3PasUsesTest.T2_TextUnmappedLines;
begin
  Assert.IsTrue(TCA.Rx(FT.Out, '(?m)^  unmapped pic1\.DoOld \(method, public, TPicOld in LibOld\) -- lines 26, 28\s*$')
    and TCA.Rx(FT.Out, '(?m)^  unmapped pic1\.MidOnly \(method, public, TOldMid in LibOld\) -- line 31\s*$'), FT.Out);
end;

procedure TDLT2c3PasUsesTest.T3_TextNoLineWhenEmpty;
begin
  Assert.IsTrue((FT0.Code = 0) and not TCA.Rx(FT0.Out, 'pas uses:'), FT0.Out);
end;

procedure TDLT2c3PasUsesTest.W1_NotRewrittenCaption;
begin
  var X: TJSONValue:= RowOf(FR3.J, 'pic1', 'Caption');
  Assert.IsTrue(Has(X, ['status', 'not-rewritten', 'kind', 'property']) and (LinesOf(X) = '22'), Show(X));
end;

procedure TDLT2c3PasUsesTest.W2_NotRewrittenPicture;
begin
  var X: TJSONValue:= RowOf(FR3.J, 'pic1', 'Picture');
  Assert.IsTrue(Has(X, ['status', 'not-rewritten']) and (LinesOf(X) = '23'), Show(X));
end;

procedure TDLT2c3PasUsesTest.W3_NoAccessSiteEdit;
begin
  Assert.AreEqual(0, CountWhere(FR3.J, 'items', 'kind', 'access-site-rewritten'), TCA.Join(TCA.Pluck(FR3.J, 'items', 'kind'), ','));
end;

procedure TDLT2c3PasUsesTest.W4_TextNotRewritten;
begin
  Assert.IsTrue(TCA.Rx(FT3.Out, '(?m)^pas uses: .*, 2 not-rewritten\s*$')
    and TCA.Rx(FT3.Out, '(?m)^  not-rewritten pic1\.Caption \(property, published, TPicOld in LibOld\) -- line 22\s*$'), FT3.Out);
end;

procedure TDLT2c3PasUsesTest.A1_ApplyEqualsDryRun;
begin
  var Dry: TJSONValue:= TCA.Node(FR.J, 'pas_uses');
  var Ap: TJSONValue:= TCA.Node(FA.J, 'pas_uses');
  Assert.IsTrue((FA.Code = 0) and (ACount(FA.J, 'pas_uses') = 11) and (Dry <> nil) and (Ap <> nil) and (Ap.ToJSON = Dry.ToJSON),  // dl:ok magic-literal@e8c5 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
    'apply: ' + (if Ap = nil then '<none>' else Ap.ToJSON));
end;

procedure TDLT2c3PasUsesTest.C0_PremiseBothTLabels;
begin
  Assert.IsTrue(TCA.Rx(FC0, '(?s)FMX\.StdCtrls\.TLabel.*Vcl\.StdCtrls\.TLabel'), FC0);
end;

procedure TDLT2c3PasUsesTest.C1_VclWordWrap;
begin
  Assert.IsTrue(IsVcl(RowOf(FCVcl.J, 'Label1', 'WordWrap'), 'property'), Show(RowOf(FCVcl.J, 'Label1', 'WordWrap')));
end;

procedure TDLT2c3PasUsesTest.C2_VclLayout;
begin
  Assert.IsTrue(IsVcl(RowOf(FCVcl.J, 'Label1', 'Layout'), 'property'), Show(RowOf(FCVcl.J, 'Label1', 'Layout')));
end;

procedure TDLT2c3PasUsesTest.C3_GhostMemberNotFound;
begin
  var X: TJSONValue:= RowOf(FCVcl.J, 'Label1', 'Ghost');
  Assert.IsTrue(Has(X, ['resolution', 'member-not-found', 'kind', '', 'declaring_unit', '', 'status', 'unmapped']), Show(X));
end;

procedure TDLT2c3PasUsesTest.C4_UsesOrderLastWins;
begin
  Assert.IsTrue(IsVcl(RowOf(FCOrder.J, 'Label1', 'Layout'), 'property'), Show(RowOf(FCOrder.J, 'Label1', 'Layout')));
end;

procedure TDLT2c3PasUsesTest.C5_FmxControl;
begin
  var X: TJSONValue:= RowOf(FCFmx.J, 'Label1', 'WordWrap');
  Assert.IsTrue(Has(X, ['resolution', 'resolved', 'declaring_unit', 'FMX.StdCtrls', 'declared_in', 'TLabel']), Show(X));
end;

procedure TDLT2c3PasUsesTest.C6_FmxLayoutNotFound;
begin
  var X: TJSONValue:= RowOf(FCFmx.J, 'Label1', 'Layout');
  Assert.IsTrue(Has(X, ['resolution', 'member-not-found', 'declaring_unit', '']), Show(X));
end;

procedure TDLT2c3PasUsesTest.C7_InferredVcl;
begin
  Assert.IsTrue((FCNone.J <> nil) and (TCA.Str(FCNone.J, 'refused') = 'false') and IsVcl(RowOf(FCNone.J, 'Label1', 'WordWrap'), 'property')
    and Eq(FCNone.J, 'qualify_fixes[0].outcome', 'inferred') and Eq(FCNone.J, 'qualify_fixes[0].chosen', 'Vcl.StdCtrls.TLabel'), FCNone.Out);
end;

procedure TDLT2c3PasUsesTest.C8_TextInferenceWarning;
begin
  Assert.IsTrue(TCA.Rx(FCNoneTxt, '#convert TLabel resolved to Vcl\.StdCtrls\.TLabel \(line 1\): inferred from the form file CNone\.dfm \(VCL\); ' +
    'qualify the line to silence this: #convert Vcl\.StdCtrls\.TLabel -> TStaticText'), FCNoneTxt);
end;

procedure TDLT2c3PasUsesTest.C9_QualifiedBook;
begin
  Assert.IsTrue(IsVcl(RowOf(FCNoneQ.J, 'Label1', 'Layout'), 'property'), Show(RowOf(FCNoneQ.J, 'Label1', 'Layout')));
end;

procedure TDLT2c3PasUsesTest.C10_EveryRowResolution;
begin
  var Missing: Integer:= 0;
  var V: TJSONValue:= TCA.Node(FCVcl2.J, 'pas_uses');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (TCA.Str(E, 'instance') <> '') and (TCA.Str(E, 'resolution') = '') then
        Inc(Missing);
  Assert.IsTrue((Missing = 0) and (TCA.Str(RowOf(FXJ, 'a1', 'XTag'), 'resolution') = 'resolved'), FCVcl2.Out);
end;

procedure TDLT2c3PasUsesTest.K_InfoPasUses;
begin
  Assert.IsTrue((FInfo <> nil) and (TCA.Str(FInfo, 'capabilities.pas_uses') = 'true'), 'capabilities.pas_uses is true');
end;

procedure TDLT2c3PasUsesTest.K2_InfoPasUsesResolution;
begin
  Assert.IsTrue((FInfo <> nil) and (TCA.Str(FInfo, 'capabilities.pas_uses_resolution') = 'true'), 'capabilities.pas_uses_resolution is true');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3PasUsesTest);

end.
