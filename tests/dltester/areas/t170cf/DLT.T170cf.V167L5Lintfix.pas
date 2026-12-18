unit DLT.T170cf.V167L5Lintfix;

/// <summary>Twin of run_v167_L5_LINTFIX.ps1 (1.67 lane L5-LINTFIX): three lint-rule INBOX items. A: property-accessor-name stays silent for a property whose Get/Set accessor is a virtual of a LIBRARY ancestor (TDirect with a library parent, TViaMid through a project parent), still fires for GetCapX of Caption, keeps the finding without a library (refusal pinned) and agrees under lint-all. B: discarded-effect-free-result does not report the else-value of a Delphi 13 if-expression whose else ends the line (else at line start stays silent; a discarded call after an if-statement then and a plain discarded call still fire). C: review-marker-unused under a narrowed --rule list accounts live markers of a rule outside the list (lint-all list, lint-all alone, lint of one file) and still reports a stale marker of a rule outside the list.</summary>
/// <remarks>The runner's 14 Check lines = 14 tests, 1:1 (A1-A5, B1-B4, C0-C4); the fixtures are the runner's here-strings written as ASCII CRLF files. The engine is spawned or hosted as TT3.Go decides (index, lint, lint-all, allow); the scratch folder is a TC4Fx run-root folder. Category t170cf.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_L5_LINTFIX.ps1 twin.</summary>
  [TestFixture]
  [Category('t170cf')]
  TDLT170cfV167L5LintfixTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170cfL5_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  IDS: array[0..13] of string = (
    'A1. TDirect(TLibComp): Name read GetZName / write SetZName silent (SetName is a library virtual)',
    'A2. TViaMid(TMid(TLibComp)): same property silent through the project parent',
    'A3. positive control: GetCapX of Caption still fires',
    'A4. no library: the exemption cannot be proven, the finding stays (refusal pinned)',
    'A5. lint-all agrees: only GetCapX',
    'B1. else at end of line: the else-value of `Result:= if .. else` is not "discarded"',
    'B2. else at line start: silent',
    'B3. positive control: Twice(6) after an if-STATEMENT `then` fires',
    'B4. positive control: plain Twice(7); fires',
    'C0. sanity: three markers written',
    'C1. lint-all --rule list: live markers of unlisted rules are not called unused',
    'C2. lint-all --rule review-marker-unused alone: same',
    'C3. lint <file> --rule list: same',
    'C4. positive control: the stale unused-parameter marker in U2 IS reported by the narrowed run');

function Run(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= TT3.Go(pFx, pArgs, False).Both;
end;

function Has(const pOut, pRe: string): Boolean;
begin
  Result:= TT4cs6.Rx(pOut, pRe);
end;

function UAccSrc: string;
begin
  Result:= TT4cs6.Src(['unit UAcc;', '', 'interface', '', 'uses LibComp, UMid;', '', 'type', '  TDirect = class(TLibComp)', '  private',
    '    function GetZName: string;', '    procedure SetZName(const pValue: string);', '    function GetCapX: string;', '  public',
    '    property Name: string read GetZName write SetZName;', '    property Caption: string read GetCapX;', '  end;', '',
    '  TViaMid = class(TMid)', '  private', '    function GetZName: string;', '    procedure SetZName(const pValue: string);', '  public',
    '    property Name: string read GetZName write SetZName;', '  end;', '', 'implementation', '',
    'function TDirect.GetZName: string;', 'begin', '  Result:= '''';', 'end;', '',
    'procedure TDirect.SetZName(const pValue: string);', 'begin', '  inherited SetName(pValue);', 'end;', '',
    'function TDirect.GetCapX: string;', 'begin', '  Result:= '''';', 'end;', '',
    'function TViaMid.GetZName: string;', 'begin', '  Result:= '''';', 'end;', '',
    'procedure TViaMid.SetZName(const pValue: string);', 'begin', '  inherited SetName(pValue);', 'end;', '', 'end.']);
end;

function UIfeSrc: string;
begin
  Result:= TT4cs6.Src(['unit UIfe;', '', 'interface', '', 'function Twice(pA: Integer): Integer;', 'function PickEol(pB: Boolean): Integer;',
    'function PickBol(pB: Boolean): Integer;', 'function PickArg(pB: Boolean): Integer;', 'procedure Discard;', '', 'implementation', '',
    'function Twice(pA: Integer): Integer;', 'begin', '  Result:= pA * 2;', 'end;', '',
    'function PickEol(pB: Boolean): Integer;', 'begin', '  Result:= if pB then 1 else', '    Twice(3);', 'end;', '',
    'function PickBol(pB: Boolean): Integer;', 'begin', '  Result:= if pB then 1', '    else Twice(4);', 'end;', '',
    'function PickArg(pB: Boolean): Integer;', 'begin', '  Result:= Twice(', '    if pB then 1 else', '    Twice(5));', 'end;', '',
    'procedure Discard;', 'begin', '  if PickEol(True) > 0 then', '    Twice(6);', '  Twice(7);', 'end;', '', 'end.']);
end;

procedure TDLT170cfV167L5LintfixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170cfl5');
  try
    // ---- A property-accessor-name
    Fx.Put('lib\LibComp.pas', TT4cs6.Src(['unit LibComp;', '', 'interface', '', 'type', '  TLibComp = class', '  private', '    FName: string;', '  protected',
      '    procedure SetName(const pValue: string); virtual;', '  public', '    property Name: string read FName write SetName;', '  end;', '',
      'implementation', '', 'procedure TLibComp.SetName(const pValue: string);', 'begin', '  FName:= pValue;', 'end;', '', 'end.']));
    Fx.Put('lib\LibPkg.dpr', TT4cs6.Src(['program LibPkg;', '', 'uses', '  LibComp in ''LibComp.pas'';', '', 'begin', 'end.']));
    Fx.Put('prj\UMid.pas', TT4cs6.Src(['unit UMid;', '', 'interface', '', 'uses LibComp;', '', 'type', '  TMid = class(TLibComp)', '  end;', '', 'implementation', '', 'end.']));
    Fx.Put('prj\UAcc.pas', UAccSrc);
    Fx.Put('prj\Prj.dpr', TT4cs6.Src(['program Prj;', '', 'uses', '  UMid in ''UMid.pas'',', '  UAcc in ''UAcc.pas'';', '', 'begin', 'end.']));
    var LibDb: string:= Fx.P('out\lib.sqlite');
    var PrjDb: string:= Fx.P('out\prj.sqlite');
    Run(Fx, ['index', '--project', Fx.P('lib\LibPkg.dpr'), '--db', LibDb]);
    Run(Fx, ['index', '--project', Fx.P('prj\Prj.dpr'), '--db', PrjDb]);
    var UAcc: string:= Fx.P('prj\UAcc.pas');
    var A: string:= Run(Fx, ['lint', UAcc, '--db', PrjDb, '--library-db', LibDb, '--rule', 'property-accessor-name']);
    FRec.Add(IDS[0], not Has(A, 'UAcc\.pas:14:'), A);
    FRec.Add(IDS[1], not Has(A, 'UAcc\.pas:23:'), A);
    FRec.Add(IDS[2], Has(A, 'UAcc\.pas:15:\d+\s+\[info\] property-accessor-name'), A);
    var A4: string:= Run(Fx, ['lint', UAcc, '--db', PrjDb, '--library-db', 'none', '--rule', 'property-accessor-name']);
    FRec.Add(IDS[3], Has(A4, 'UAcc\.pas:14:\d+\s+\[info\] property-accessor-name'), A4);
    var A5: string:= Run(Fx, ['lint-all', '--db', PrjDb, '--library-db', LibDb, '--rule', 'property-accessor-name', '--output', Fx.P('out\a5.txt')]);
    FRec.Add(IDS[4], (not Has(A5, 'UAcc\.pas:(14|23):')) and Has(A5, 'UAcc\.pas:15:'), A5);
    // ---- B discarded-effect-free-result
    Fx.Put('ife\UIfe.pas', UIfeSrc);
    Fx.Put('ife\Ife.dpr', TT4cs6.Src(['program Ife;', '', 'uses', '  UIfe in ''UIfe.pas'';', '', 'begin', '  Discard;', 'end.']));
    var IfeDb: string:= Fx.P('out\ife.sqlite');
    Run(Fx, ['index', '--project', Fx.P('ife\Ife.dpr'), '--db', IfeDb]);
    var B: string:= Run(Fx, ['lint', Fx.P('ife\UIfe.pas'), '--db', IfeDb, '--library-db', 'none', '--rule', 'discarded-effect-free-result']);
    FRec.Add(IDS[5], not Has(B, 'UIfe\.pas:21:'), B);
    FRec.Add(IDS[6], not Has(B, 'UIfe\.pas:2[67]:'), B);
    FRec.Add(IDS[7], Has(B, 'UIfe\.pas:40:\d+\s+\[info\] discarded-effect-free-result'), B);
    FRec.Add(IDS[8], Has(B, 'UIfe\.pas:41:\d+\s+\[info\] discarded-effect-free-result'), B);
    // ---- C narrowed --rule list and marker judgement
    Fx.Put('mk\U1.pas', TT4cs6.Src(['unit U1;', '', 'interface', '', 'procedure P1(pA: Integer);', '', 'implementation', '', 'uses U2;', '',
      'procedure P1(pA: Integer);', 'var', '  LUnused: Integer;', 'begin', '  try', '    P1(1);', '  except', '  end;', 'end;', '', 'end.']));
    Fx.Put('mk\U2.pas', TT4cs6.Src(['unit U2;', '', 'interface', '', 'procedure P2;', '', 'implementation', '', 'procedure P2;', 'begin', 'end;', '', 'end.']));
    Fx.Put('mk\Fx.dpr', TT4cs6.Src(['program Fx;', '', 'uses', '  U1 in ''U1.pas'',', '  U2 in ''U2.pas'';', '', 'begin', '  P1(0);', 'end.']));
    var MkDb: string:= Fx.P('out\mk.sqlite');
    var U1: string:= Fx.P('mk\U1.pas');
    Run(Fx, ['index', '--project', Fx.P('mk\Fx.dpr'), '--db', MkDb]);
    Run(Fx, ['allow', U1, '--fix-line', '9', '--fix-rule', 'unused-unit-in-uses', '--apply', '--reason', 'REVIEWED 2026-12-07 fixture', '--db', MkDb, '--library-db', 'none']);
    Run(Fx, ['allow', U1, '--fix-line', '11', '--fix-rule', 'unused-parameter', '--apply', '--reason', 'REVIEWED 2026-12-07 fixture', '--db', MkDb, '--library-db', 'none']);
    Run(Fx, ['allow', U1, '--fix-line', '13', '--fix-rule', 'unused-local', '--apply', '--reason', 'REVIEWED 2026-12-07 fixture', '--db', MkDb, '--library-db', 'none']);
    // a STALE marker of a rule outside the list: P2 has no unused parameter
    var U2Text: string:= TFile.ReadAllText(Fx.P('mk\U2.pas'), TEncoding.ASCII);
    U2Text:= U2Text.Replace('procedure P2;'#13#10'begin', 'procedure P2;  // dl:ok unused-parameter@0001 -- REVIEWED 2026-12-07 stale on purpose'#13#10'begin');
    Fx.Put('mk\U2.pas', U2Text);
    Run(Fx, ['index', '--project', Fx.P('mk\Fx.dpr'), '--db', MkDb]);
    FRec.Add(IDS[9], Length(TFile.ReadAllText(U1, TEncoding.ASCII).Split(['dl:ok'], TStringSplitOptions.None)) = 4, '');  // dl:ok magic-literal@075a -- REVIEWED 2026-12-18 TESTCONVCF: test constant
    var C1: string:= Run(Fx, ['lint-all', '--db', MkDb, '--library-db', 'none', '--rule', 'review-marker-unused,unit-used-by-no-unit', '--output', Fx.P('out\c1.txt')]);
    FRec.Add(IDS[10], not Has(C1, 'U1\.pas:\d+:\d+\s+\[hint\] review-marker-unused'), C1);
    var C2: string:= Run(Fx, ['lint-all', '--db', MkDb, '--library-db', 'none', '--rule', 'review-marker-unused', '--output', Fx.P('out\c2.txt')]);
    FRec.Add(IDS[11], not Has(C2, 'U1\.pas:\d+:\d+\s+\[hint\] review-marker-unused'), C2);
    var C3: string:= Run(Fx, ['lint', U1, '--db', MkDb, '--library-db', 'none', '--rule', 'review-marker-unused,unit-used-by-no-unit']);
    FRec.Add(IDS[12], not Has(C3, 'U1\.pas:\d+:\d+\s+\[hint\] review-marker-unused'), C3);
    FRec.Add(IDS[13], Has(C1, 'U2\.pas:\d+:\d+\s+\[hint\] review-marker-(unused|placeholder-hash)'), C1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT170cfV167L5LintfixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170cfV167L5LintfixTest.T170cfL5_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170cfL5_Check', IDS);
  TDUnitX.RegisterTestFixture(TDLT170cfV167L5LintfixTest);

end.
