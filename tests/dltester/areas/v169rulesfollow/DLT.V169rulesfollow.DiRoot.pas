unit DLT.V169rulesfollow.DiRoot;

/// <summary>Lane RULES-FOLLOW (1.69, owner ruling 2026-12-15): when nothing calls a registration routine,
/// di-registration-unreachable reports only the ROOT of the unreachable chain -- not the helpers reached only from
/// it. A helper also reached from a live caller stays silent (it is live). R3 (same day): di-resolve-unregistered checks a
/// Resolve<I> in any expression position (an if-condition, an argument), not only an assigned one.</summary>
/// <remarks>Fixture tests\dltester\areas\v169rulesfollow\fixtures\di (a program, a types unit, a config unit) is
/// copied to a scratch folder, indexed into a scratch DB and linted with `lint-all --rule
/// di-registration-unreachable`. Positive controls: the dead roots (one holding registrations, one holding none)
/// and a dead two-routine cycle (no caller-free root) still fire. R3 fixture fixtures\resolve: the assigned Resolve still fires
/// (positive control); a registered interface and a TryResolve in an expression stay silent. Category v169rulesfollow.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>di-registration-unreachable reports the root of a dead registration chain only.</summary>
  [TestFixture]
  [Category('v169rulesfollow')]
  TDLTV169RulesfollowDiRootTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V169RulesfollowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T3s3.Common,
  DLT.TwinKit;

const
  CRule = 'di-registration-unreachable';
  CCfgUnit = 'RFConfig.pas';
  CRuleRes = 'di-resolve-unregistered';
  CUseUnit = 'RRUse.pas';
  CFireRoots = 4;     { FIRE lines of fixtures\di }
  CFireResolves = 3;  { FIRE lines of fixtures\resolve }

procedure TDLTV169RulesfollowDiRootTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169rulesfollow');
  try
    var Src: string:= Fx.P('di');
    Fx.CopyFixture('tests\dltester\areas\v169rulesfollow\fixtures\di', 'di');
    Fx.Put('cfg.json', '{}');
    var Db: string:= Fx.P('di.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('d0 fixture indexed', TFile.Exists(Db), '');
    var Got: TArray<string>:= TT3s3.Found(Fx, ['--db', Db, '--config', Fx.P('cfg.json'), '--rule', CRule]);
    var Want: TArray<string>:= TT3s3.Wanted(Src, CRule);
    var Cfg: string:= TFile.ReadAllText(TPath.Combine(Src, CCfgUnit));
    var Detail: string:= '(got: ' + TTwinKit.Join(Got) + '; want: ' + TTwinKit.Join(Want) + ')';
    var KeyOf: TFunc<string, string>:=
      function(pHeader: string): string
      begin
        Result:= CCfgUnit + ':' + IntToStr(TT3.LineOfText(Cfg, pHeader + ' // FIRE')) + ' ' + CRule;
      end;
    var SilentKey: TFunc<string, string>:=
      function(pHeader: string): string
      begin
        Result:= CCfgUnit + ':' + IntToStr(TT3.LineOfText(Cfg, pHeader)) + ' ' + CRule;
      end;
    FRec.Add('d1 positive control: the dead root holding registrations fires', TTwinKit.Has(Got, KeyOf('procedure RegisterDeadServer;')), Detail);
    FRec.Add('d2 a helper reached only from the dead root is silent', not TTwinKit.Has(Got, SilentKey('procedure RegisterDeadHelper;')), Detail);
    FRec.Add('d3 positive control: a dead root with no registration of its own fires', TTwinKit.Has(Got, KeyOf('procedure RegisterDeadTop;')), Detail);
    FRec.Add('d4 the registration leaf reached only from that root is silent', not TTwinKit.Has(Got, SilentKey('procedure RegisterDeadLeaf;')), Detail);
    FRec.Add('d5 a helper also reached from the live root is silent', not TTwinKit.Has(Got, SilentKey('procedure RegisterShared;')), Detail);
    FRec.Add('d6 a dead cycle with no caller-free root keeps both owners', TTwinKit.Has(Got, KeyOf('procedure RegisterCycleA;')) and
      TTwinKit.Has(Got, KeyOf('procedure RegisterCycleB;')), Detail);
    FRec.Add('d7 exactly the FIRE lines fire (4)', (Length(Want) = CFireRoots) and (Length(TTwinKit.Minus(Got, Want)) = 0) and
      (Length(TTwinKit.Minus(Want, Got)) = 0), Detail);
    // R3 (controller 2026-12-15, gap from ORM-TAIL): di-resolve-unregistered checks a Resolve<I> in any expression position
    var RSrc: string:= Fx.P('resolve');
    Fx.CopyFixture('tests\dltester\areas\v169rulesfollow\fixtures\resolve', 'resolve');
    var RDb: string:= Fx.P('resolve.sqlite');
    TT3.Go(Fx, ['index', RSrc, '--db', RDb]);
    var RGot: TArray<string>:= TT3s3.Found(Fx, ['--db', RDb, '--config', Fx.P('cfg.json'), '--rule', CRuleRes]);
    var RWant: TArray<string>:= TT3s3.Wanted(RSrc, CRuleRes);
    var RUse: string:= TFile.ReadAllText(TPath.Combine(RSrc, CUseUnit));
    var RDetail: string:= '(got: ' + TTwinKit.Join(RGot) + '; want: ' + TTwinKit.Join(RWant) + ')';
    var RKey: TFunc<string, string>:=
      function(pText: string): string
      begin
        Result:= CUseUnit + ':' + IntToStr(TT3.LineOfText(RUse, pText)) + ' ' + CRuleRes;
      end;
    FRec.Add('r1 positive control: an assigned Resolve of an unregistered interface fires', TTwinKit.Has(RGot, RKey('X := GlobalContainer.Resolve<IRrMissing>;')), RDetail);
    FRec.Add('r2 a Resolve in an if-condition fires', TTwinKit.Has(RGot, RKey('if GlobalContainer.Resolve<IRrMissing> <> nil')), RDetail);
    FRec.Add('r3 a Resolve passed as an argument fires', TTwinKit.Has(RGot, RKey('Take(GlobalContainer.Resolve<IRrMissing>);')), RDetail);
    FRec.Add('r4 negative: a registered interface resolved in an expression is silent', not TTwinKit.Has(RGot, RKey('if GlobalContainer.Resolve<IRrReg> <> nil')), RDetail);
    FRec.Add('r5 a TryResolve in an expression is silent', not TTwinKit.Has(RGot, RKey('if GlobalContainer.TryResolve<IRrMissing>(X)')), RDetail);
    FRec.Add('r6 exactly the FIRE lines fire (3)', (Length(RWant) = CFireResolves) and (Length(TTwinKit.Minus(RGot, RWant)) = 0) and
      (Length(TTwinKit.Minus(RWant, RGot)) = 0), RDetail);
  finally
    Fx.Free;  end;
end;

procedure TDLTV169RulesfollowDiRootTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169RulesfollowDiRootTest.V169RulesfollowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V169RulesfollowCheck', ['d0 fixture indexed',
    'd1 positive control: the dead root holding registrations fires',
    'd2 a helper reached only from the dead root is silent',
    'd3 positive control: a dead root with no registration of its own fires',
    'd4 the registration leaf reached only from that root is silent',
    'd5 a helper also reached from the live root is silent',
    'd6 a dead cycle with no caller-free root keeps both owners',
    'd7 exactly the FIRE lines fire (4)',
    'r1 positive control: an assigned Resolve of an unregistered interface fires',
    'r2 a Resolve in an if-condition fires',
    'r3 a Resolve passed as an argument fires',
    'r4 negative: a registered interface resolved in an expression is silent',
    'r5 a TryResolve in an expression is silent',
    'r6 exactly the FIRE lines fire (3)']);
  TDUnitX.RegisterTestFixture(TDLTV169RulesfollowDiRootTest);

end.
