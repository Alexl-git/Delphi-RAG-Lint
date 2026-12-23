unit DLT.V250fpfix2510.Rules;

/// <summary>Tests of FPFIX25-10: each rule keeps its true positive (control) and goes silent on the false-positive shape: an OFF switch tested twice, a numeric trio, a (node, source) pair, SQL text, a bare-identifier copy, a form class, an adapter class, a [Test] method; unused-enum-value reports a type with many unused values once.</summary>
/// <remarks>Fixtures are written into a scratch folder, indexed, and linted with `lint-all --rule` (ifdef-undefined-symbol with `lint --project`). Category v250fpfix2510.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One fixture per rule family of the lane.</summary>
  [TestFixture]
  [Category('v250fpfix2510')]
  TDLV250FpFix2510Test = class
  strict private
    FFx: TC4Fx;
    function LintAll(const pName, pRule, pUnit: string): Integer;
    function LintFile(const pName, pRule, pUnit: string): Integer;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>ifdef-undefined-symbol: TRACE_CODESITE tested twice is an OFF switch (silent); once-tested TYPO_ONCE and a twice-tested typo with a near spelling still fire.</summary>
    [Test] procedure IfdefOffSwitchIsSilent;
    /// <summary>unused-enum-value: six unused values of one type are ONE finding; two unused values stay two (control).</summary>
    [Test] procedure UnusedEnumCollapsesLargeTypes;
    /// <summary>data-clump: an all-Integer trio and a (TTSNode, string, Integer) group are silent; a mixed trio stays one finding (control).</summary>
    [Test] procedure DataClumpScalarAndNodeShapes;
    /// <summary>repeated-string-literal: SQL text and an UPPER_CASE column name typed 5 times are silent; prose typed 5 times fires (control).</summary>
    [Test] procedure RepeatedLiteralSqlIsSilent;
    /// <summary>derived-variable: `FStart := FX` (a copy) in two methods is silent; `FArea := FW * FH` in two methods fires (control).</summary>
    [Test] procedure DerivedVariableCopyIsSilent;
    /// <summary>low-cohesion: a TForm descendant is silent; the same class without the ancestor fires (control).</summary>
    [Test] procedure LowCohesionFormIsSilent;
    /// <summary>too-many-children: a TForm base with 11 heirs is silent; a plain base with 11 heirs fires (control).</summary>
    [Test] procedure TooManyChildrenFormBaseIsSilent;
    /// <summary>middle-man: a class implementing an interface (adapter) is silent; the plain forwarding class fires (control).</summary>
    [Test] procedure MiddleManAdapterIsSilent;
    /// <summary>feature-envy: a [Test] method is silent; the same method without the attribute fires (control).</summary>
    [Test] procedure FeatureEnvyTestMethodIsSilent;
    /// <summary>global-set-in-initialization-never-freed: a TRegEx global is silent; a TStringList global still fires (control).</summary>
    [Test] procedure GlobalRegExIsSilent;
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4as5.Common;

const
  DPROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>P.dpr</MainSource>' +
    '<DCC_Define>EUREKALOG;$(DCC_Define)</DCC_Define></PropertyGroup></Project>';

function CountLines(const pOut, pRule: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Split([#10]) do
    if L.Contains(pRule) then Inc(Result);
end;

function TDLV250FpFix2510Test.LintAll(const pName, pRule, pUnit: string): Integer;
begin
  FFx.Put(pName + '\' + pName + '.pas', pUnit);
  var Db: string:= FFx.P(pName + '.sqlite');
  var Ix: TDLProcResult:= TT45.Go(FFx, ['index', FFx.P(pName), '--db', Db]);
  Assert.AreEqual(0, Ix.ExitCode, 'index exits 0');
  var R: TDLProcResult:= TT45.Go(FFx, ['lint-all', '--db', Db, '--library-db', 'none', '--rule', pRule]);
  Result:= CountLines(R.StdOut, '] ' + pRule + ':');
end;

function TDLV250FpFix2510Test.LintFile(const pName, pRule, pUnit: string): Integer;
begin
  FFx.Put(pName + '\P.dproj', DPROJ);
  FFx.Put(pName + '\' + pName + '.pas', pUnit);
  var R: TDLProcResult:= TT45.Go(FFx, ['lint', FFx.P(pName + '\' + pName + '.pas'), '--project', FFx.P(pName + '\P.dproj'), '--rule', pRule]);
  Result:= CountLines(R.StdOut, pRule);
end;

procedure TDLV250FpFix2510Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v250fpfix2510');
end;

procedure TDLV250FpFix2510Test.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV250FpFix2510Test.IfdefOffSwitchIsSilent;
begin
  Assert.AreEqual(0, LintFile('ifoff', 'ifdef-undefined-symbol', TT45.Ln(['unit ifoff;', 'interface', 'implementation',
    '{$IFDEF TRACE_CODESITE}', '{$ENDIF}', 'procedure P;', 'begin', '{$IFDEF TRACE_CODESITE}', '{$ENDIF}', 'end;', 'end.'])),
    'an OFF switch tested twice with no near spelling is silent');
  Assert.AreEqual(1, LintFile('iftypo', 'ifdef-undefined-symbol', TT45.Ln(['unit iftypo;', 'interface', 'implementation',
    '{$IFDEF TYPO_ONCE}', '{$ENDIF}', 'end.'])), 'control: a symbol tested once still fires');
  Assert.AreEqual(2, LintFile('ifnear', 'ifdef-undefined-symbol', TT45.Ln(['unit ifnear;', 'interface', 'implementation',
    '{$IFDEF EUREKALGO}', '{$ENDIF}', '{$IFDEF EUREKALGO}', '{$ENDIF}', 'end.'])),
    'control: a twice-tested typo with a near defined spelling still fires');
end;

procedure TDLV250FpFix2510Test.UnusedEnumCollapsesLargeTypes;
begin
  Assert.AreEqual(1, LintAll('enbig', 'unused-enum-value', TT45.Ln(['unit enbig;', 'interface', 'type',
    '  TBig = (bgUsed, bgA, bgB, bgC, bgD, bgE, bgF);', 'procedure Use;', 'implementation',
    'procedure Use;', 'var B: TBig;', 'begin', '  B:= bgUsed;', '  if B = bgUsed then Exit;', 'end;', 'end.'])),
    'six unused values of one type are one finding');
  Assert.AreEqual(2, LintAll('ensmall', 'unused-enum-value', TT45.Ln(['unit ensmall;', 'interface', 'type',
    '  TSmall = (smUsed, smA, smB);', 'procedure Use;', 'implementation',
    'procedure Use;', 'var B: TSmall;', 'begin', '  B:= smUsed;', '  if B = smUsed then Exit;', 'end;', 'end.'])),
    'control: two unused values stay two findings');
end;

procedure TDLV250FpFix2510Test.DataClumpScalarAndNodeShapes;
begin
  var Trio: string:= '(pA: Integer; pB: Integer; pC: Integer)';
  Assert.AreEqual(0, LintAll('dcint', 'data-clump', TT45.Ln(['unit dcint;', 'interface',
    'procedure One' + Trio + ';', 'procedure Two' + Trio + ';', 'procedure Three' + Trio + ';', 'implementation',
    'var GSink: Integer;',
    'procedure One' + Trio + '; begin GSink:= pA + pB + pC; end;',
    'procedure Two' + Trio + '; begin GSink:= pA - pB - pC; end;',
    'procedure Three' + Trio + '; begin GSink:= pA * pB * pC; end;', 'end.'])), 'an all-Integer trio is silent');
  var Node: string:= '(pNode: TTSNode; const pSource: string; pDepth: Integer)';
  Assert.AreEqual(0, LintAll('dcnode', 'data-clump', TT45.Ln(['unit dcnode;', 'interface', 'type', '  TTSNode = Integer;',
    'procedure One' + Node + ';', 'procedure Two' + Node + ';', 'procedure Three' + Node + ';', 'implementation',
    'var GSink: Integer;',
    'procedure One' + Node + '; begin GSink:= pNode + pDepth + Length(pSource); end;',
    'procedure Two' + Node + '; begin GSink:= pNode - pDepth - Length(pSource); end;',
    'procedure Three' + Node + '; begin GSink:= pNode * pDepth * Length(pSource); end;', 'end.'])), 'a (node, source, depth) group is silent');
  var Mixed: string:= '(pLeft: Integer; pTop: Integer; pCaption: string)';
  Assert.AreEqual(1, LintAll('dcmixed', 'data-clump', TT45.Ln(['unit dcmixed;', 'interface',
    'procedure One' + Mixed + ';', 'procedure Two' + Mixed + ';', 'procedure Three' + Mixed + ';', 'implementation',
    'var GSink: Integer;',
    'procedure One' + Mixed + '; begin GSink:= pLeft + pTop + Length(pCaption); end;',
    'procedure Two' + Mixed + '; begin GSink:= pLeft - pTop - Length(pCaption); end;',
    'procedure Three' + Mixed + '; begin GSink:= pLeft * pTop * Length(pCaption); end;', 'end.'])), 'control: a mixed trio is one finding');
end;

procedure TDLV250FpFix2510Test.RepeatedLiteralSqlIsSilent;
begin
  var Lines: TArray<string>:= ['unit rlsql;', 'interface', 'procedure Use;', 'implementation', 'var GS: string;', 'procedure Use;', 'begin'];
  for var I: Integer:= 1 to 5 do
    Lines:= Lines + ['  GS:= ''select NAME, ID from CUSTOMERS where ID = 1'';', '  GS:= ''OLDFLDRID_COLUMN'';'];
  Lines:= Lines + ['end;', 'end.'];
  Assert.AreEqual(0, LintAll('rlsql', 'repeated-string-literal', TT45.Ln(Lines)), 'SQL text and an UPPER_CASE column name are silent');
  Lines:= ['unit rlprose;', 'interface', 'procedure Use;', 'implementation', 'var GS: string;', 'procedure Use;', 'begin'];
  for var I: Integer:= 1 to 5 do
    Lines:= Lines + ['  GS:= ''Operation completed successfully'';'];
  Lines:= Lines + ['end;', 'end.'];
  Assert.AreEqual(1, LintAll('rlprose', 'repeated-string-literal', TT45.Ln(Lines)), 'control: repeated prose fires once');
end;

procedure TDLV250FpFix2510Test.DerivedVariableCopyIsSilent;
begin
  Assert.AreEqual(0, LintAll('dvcopy', 'derived-variable', TT45.Ln(['unit dvcopy;', 'interface', 'type', '  TDrag = class', '  private',
    '    FStart: Integer;', '    FX: Integer;', '  public', '    procedure Down;', '    procedure Move;', '  end;', 'implementation',
    'procedure TDrag.Down; begin FStart:= FX; end;', 'procedure TDrag.Move; begin FStart:= FX; end;', 'end.'])),
    'a field assigned a bare identifier is a copy, not a derived variable');
  Assert.AreEqual(1, LintAll('dvarea', 'derived-variable', TT45.Ln(['unit dvarea;', 'interface', 'type', '  TBox = class', '  private',
    '    FArea: Integer;', '    FW: Integer;', '    FH: Integer;', '  public', '    procedure SetW;', '    procedure SetH;', '  end;', 'implementation',
    'procedure TBox.SetW; begin FW:= 1; FArea:= FW * FH; end;', 'procedure TBox.SetH; begin FH:= 2; FArea:= FW * FH; end;', 'end.'])),
    'control: a computed field recomputed at two sites fires');
end;

function ClassWithMethods(const pUnit, pAncestor: string; pCount: Integer): string;
begin
  var Decl: TArray<string>:= ['unit ' + pUnit + ';', 'interface', 'type', '  TBig = class' + pAncestor, '  private'];
  for var I: Integer:= 1 to pCount do
    Decl:= Decl + ['    FA' + IntToStr(I) + ': Integer;'];
  Decl:= Decl + ['  public'];
  for var I: Integer:= 1 to pCount do
    Decl:= Decl + ['    procedure M' + IntToStr(I) + ';'];
  Decl:= Decl + ['  end;', 'implementation'];
  for var I: Integer:= 1 to pCount do
    Decl:= Decl + ['procedure TBig.M' + IntToStr(I) + '; begin FA' + IntToStr(I) + ':= ' + IntToStr(I) + '; end;'];
  Result:= TT45.Ln(Decl + ['end.']);
end;

procedure TDLV250FpFix2510Test.LowCohesionFormIsSilent;
begin
  Assert.AreEqual(0, LintAll('lcform', 'low-cohesion', ClassWithMethods('lcform', '(TForm)', 28)), 'a TForm descendant is silent');
  Assert.AreEqual(1, LintAll('lcplain', 'low-cohesion', ClassWithMethods('lcplain', '', 28)), 'control: a plain class fires');
end;

procedure TDLV250FpFix2510Test.TooManyChildrenFormBaseIsSilent;
begin
  for var Kind: Integer:= 0 to 1 do
  begin
    var Name: string:= if Kind = 0 then 'tmcform' else 'tmcplain';
    var Lines: TArray<string>:= ['unit ' + Name + ';', 'interface', 'type', '  TBase = class' + (if Kind = 0 then '(TForm)' else '') + ' end;'];
    for var I: Integer:= 1 to 11 do
      Lines:= Lines + ['  TKid' + IntToStr(I) + ' = class(TBase) end;'];
    Lines:= Lines + ['implementation', 'end.'];
    Assert.AreEqual(Kind, LintAll(Name, 'too-many-children', TT45.Ln(Lines)),
      if Kind = 0 then 'a TForm base is silent' else 'control: a plain base with 11 heirs fires');
  end;
end;

procedure TDLV250FpFix2510Test.MiddleManAdapterIsSilent;
begin
  for var Kind: Integer:= 0 to 1 do
  begin
    var Name: string:= if Kind = 0 then 'mmadapter' else 'mmplain';
    var Lines: TArray<string>:= ['unit ' + Name + ';', 'interface', 'type', '  IFoo = interface', '    procedure A;', '  end;',
      '  TInner = class', '  public', '    procedure A;', '    procedure B;', '    procedure C;', '    procedure D;', '  end;',
      '  TProxy = class' + (if Kind = 0 then '(TInterfacedObject, IFoo)' else ''), '  private', '    FInner: TInner;', '  public',
      '    procedure A;', '    procedure B;', '    procedure C;', '    procedure D;', '  end;', 'implementation',
      'procedure TInner.A; begin end;', 'procedure TInner.B; begin end;', 'procedure TInner.C; begin end;', 'procedure TInner.D; begin end;',
      'procedure TProxy.A; begin FInner.A; end;', 'procedure TProxy.B; begin FInner.B; end;',
      'procedure TProxy.C; begin FInner.C; end;', 'procedure TProxy.D; begin FInner.D; end;', 'end.'];
    Assert.AreEqual(Kind, LintAll(Name, 'middle-man', TT45.Ln(Lines)),
      if Kind = 0 then 'an interface-implementing adapter is silent' else 'control: a plain forwarding class fires');
  end;
end;

procedure TDLV250FpFix2510Test.FeatureEnvyTestMethodIsSilent;
begin
  for var Kind: Integer:= 0 to 1 do
  begin
    var Name: string:= if Kind = 0 then 'fetest' else 'feplain';
    var Lines: TArray<string>:= ['unit ' + Name + ';', 'interface', 'type', '  TTarget = class', '  public', '    procedure A;', '    procedure B;',
      '    procedure C;', '  end;', '  TUser = class', '  public', (if Kind = 0 then '    [Test]' else ''), '    procedure Run;', '  end;', 'implementation',
      'procedure TTarget.A; begin end;', 'procedure TTarget.B; begin end;', 'procedure TTarget.C; begin end;',
      'procedure TUser.Run;', 'var T: TTarget;', 'begin', '  T:= TTarget.Create;', '  T.A;', '  T.B;', '  T.C;', 'end;', 'end.'];
    Assert.AreEqual(Kind, LintAll(Name, 'feature-envy', TT45.Ln(Lines)),
      if Kind = 0 then 'a [Test] method is silent' else 'control: the same method without the attribute fires');
  end;
end;

procedure TDLV250FpFix2510Test.GlobalRegExIsSilent;
begin
  Assert.AreEqual(0, LintAll('gsrx', 'global-set-in-initialization-never-freed', TT45.Ln(['unit gsrx;', 'interface', 'uses System.RegularExpressions;',
    'var GRx: TRegEx;', 'implementation', 'initialization', '  GRx:= TRegEx.Create(''x'');', 'end.'])), 'a TRegEx global is a value');
  Assert.AreEqual(1, LintAll('gsrl', 'global-set-in-initialization-never-freed', TT45.Ln(['unit gsrl;', 'interface', 'uses System.Classes;',
    'var GList: TStringList;', 'implementation', 'initialization', '  GList:= TStringList.Create;', 'end.'])),
    'control: a TStringList global never freed fires');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250FpFix2510Test);

end.