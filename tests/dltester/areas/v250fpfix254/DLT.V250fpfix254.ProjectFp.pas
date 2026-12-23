unit DLT.V250fpfix254.ProjectFp;

/// <summary>2.5 FPFIX25-4 (group G4, project rules): two false-positive shapes and their positive controls.
/// uses-movable-to-implementation: an interface uses entry whose unit re-exports (by type alias, as
/// DUnitX.TestFramework does) the ATTRIBUTE classes the interface section names (`[MyFixture]` is the class
/// MyFixtureAttribute; the ref stays unbound) is needed by the interface and is not movable; a unit
/// named only in the implementation still is. repeated-type-switch: `case Self of` in the methods of an enum type
/// helper is the helper doing its job (the type's behaviour in one place), not a polymorphism candidate; the same
/// switch repeated across three free routines still fires.</summary>
/// <remarks>One scratch fixture (fx\), written here, indexed by the engine under test into a scratch DB; lint-all
/// --json once per rule. No library DB, no real DB. Controls (*_ctl) keep each negative check from passing vacuously
/// when the rule does not run. Category v250fpfix254.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>uses-movable-to-implementation attribute shape and repeated-type-switch helper shape.</summary>
  [TestFixture]  // dl:ok middle-man@8b83 -- REVIEWED 2026-12-23 FPFIX25-4: DLTester twin house shape (TC4Rec recorder + TestCaseProvider), the fixture forwards to the recorder by design
  [Category('v250fpfix254')]
  TDLTV250fpfix254ProjectFpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes it and lints it once per rule.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250fpfix254Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

const
  CRLF = #13#10;

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + CRLF;  // dl:ok concat-in-loop@cde3 -- REVIEWED 2026-12-23 FPFIX25-4: test helper joins a handful of fixture lines
end;

procedure TDLTV250fpfix254ProjectFpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250fpfix254');
  try
    { uAttr re-exports the attribute classes of uAttrBase by type alias, as DUnitX.TestFramework does: the
      attribute refs stay unbound and carry the short name (MyFixture, Category) }
    Fx.Put('fx\uAttrBase.pas', Src(['unit uAttrBase;', 'interface', 'type', // dl:ok repeated-string-literal@9370 -- REVIEWED 2026-12-23 FPFIX25-4: fixture source lines written inline so each unit reads as Delphi; a constant per keyword would hide the fixture text
      '  MyFixtureAttribute = class(TCustomAttribute)', '  end;',
      '  CategoryAttribute = class(TCustomAttribute)', '  public', '    constructor Create(const S: string);', '  end;',
      'implementation', // dl:ok repeated-string-literal@f87e -- REVIEWED 2026-12-23 FPFIX25-4: fixture source lines written inline so each unit reads as Delphi; a constant per keyword would hide the fixture text
      'constructor CategoryAttribute.Create(const S: string);', 'begin', 'end;', 'end.']));
    Fx.Put('fx\uAttr.pas', Src(['unit uAttr;', 'interface', 'uses', '  uAttrBase;', 'type',
      '  MyFixtureAttribute = uAttrBase.MyFixtureAttribute;', '  CategoryAttribute = uAttrBase.CategoryAttribute;',
      '  TK = class', '  public', '    class procedure Reg(C: TClass);', '  end;',
      'implementation',
      'class procedure TK.Reg(C: TClass);', 'begin', 'end;', 'end.']));
    { uFix: uAttr names the interface attributes AND TK.Reg in the initialization -- not movable }
    Fx.Put('fx\uFix.pas', Src(['unit uFix;', 'interface', 'uses', '  uAttr;', 'type', '  [MyFixture]',
      '  [Category(''x'')]', '  TFoo = class', '  public', '    procedure Run;', '  end;', 'implementation',
      'procedure TFoo.Run;', 'begin', 'end;', 'initialization', '  TK.Reg(TFoo);', 'end.']));
    { uCtl: uAttr is named only in the implementation -- movable (positive control) }
    Fx.Put('fx\uCtl.pas', Src(['unit uCtl;', 'interface', 'uses', '  uAttr;', 'type', '  TBar = class', '  public',
      '    procedure Run;', '  end;', 'implementation', 'procedure TBar.Run;', 'begin', '  TK.Reg(TBar);', 'end;',
      'end.']));
    { uEnum: three helper methods switch on Self -- no finding }
    Fx.Put('fx\uEnum.pas', Src(['unit uEnum;', 'interface', 'type', '  TColorK = (ckRed, ckGreen, ckBlue);',
      '  TColorKHelper = record helper for TColorK', '    function Name: string;', '    function Code: Integer;',
      '    function Next: TColorK;', '  end;', 'implementation',
      'function TColorKHelper.Name: string;', 'begin', '  case Self of', '    ckRed: Result:= ''r'';',
      '    ckGreen: Result:= ''g'';', '  else Result:= ''b'';', '  end;', 'end;',
      'function TColorKHelper.Code: Integer;', 'begin', '  case Self of', '    ckRed: Result:= 1;',
      '    ckGreen: Result:= 2;', '  else Result:= 3;', '  end;', 'end;',
      'function TColorKHelper.Next: TColorK;', 'begin', '  case Self of', '    ckRed: Result:= ckGreen;',
      '    ckGreen: Result:= ckBlue;', '  else Result:= ckRed;', '  end;', 'end;', 'end.']));
    { uSw: the same switch on K in three free routines -- still fires (positive control) }
    Fx.Put('fx\uSw.pas', Src(['unit uSw;', 'interface', 'uses uEnum;', 'procedure A(K: TColorK);',
      'procedure B(K: TColorK);', 'procedure C(K: TColorK);', 'implementation',
      'procedure A(K: TColorK);', 'begin', '  case K of', '    ckRed: Writeln(1);', '  else Writeln(2);', '  end;', 'end;',
      'procedure B(K: TColorK);', 'begin', '  case K of', '    ckRed: Writeln(3);', '  else Writeln(4);', '  end;', 'end;',
      'procedure C(K: TColorK);', 'begin', '  case K of', '    ckRed: Writeln(5);', '  else Writeln(6);', '  end;', 'end;',
      'end.']));
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]).ExitCode = 0);
    var Mv: TArray<TT4bFind>:= TT4b.LintAll(Fx, Fx.Db, 'uses-movable-to-implementation');
    FRec.Add('movable_attr_not_movable: uAttr on uFix.pas:4 names the interface attributes',
      Length(TT4b.AtLine(Mv, 'uFix.pas', 4)) = 0, 'count=' + IntToStr(Length(TT4b.InFile(Mv, 'uFix.pas'))));
    FRec.Add('movable_ctl: uAttr on uCtl.pas:4 is movable', Length(TT4b.AtLine(Mv, 'uCtl.pas', 4)) = 1,
      'count=' + IntToStr(Length(Mv)));
    var Ts: TArray<TT4bFind>:= TT4b.LintAll(Fx, Fx.Db, 'repeated-type-switch');
    FRec.Add('switch_helper_self_silent: no finding in uEnum.pas', Length(TT4b.InFile(Ts, 'uEnum.pas')) = 0,
      'count=' + IntToStr(Length(TT4b.InFile(Ts, 'uEnum.pas'))));
    FRec.Add('switch_ctl: three findings in uSw.pas', Length(TT4b.InFile(Ts, 'uSw.pas')) = 3,
      'count=' + IntToStr(Length(TT4b.InFile(Ts, 'uSw.pas'))));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250fpfix254ProjectFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250fpfix254ProjectFpTest.V250fpfix254Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250fpfix254Check', ['index exits 0',
    'movable_attr_not_movable: uAttr on uFix.pas:4 names the interface attributes',
    'movable_ctl: uAttr on uCtl.pas:4 is movable',
    'switch_helper_self_silent: no finding in uEnum.pas',
    'switch_ctl: three findings in uSw.pas']);
  TDUnitX.RegisterTestFixture(TDLTV250fpfix254ProjectFpTest);

end.
