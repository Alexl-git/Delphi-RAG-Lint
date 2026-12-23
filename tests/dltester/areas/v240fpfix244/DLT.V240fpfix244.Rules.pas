unit DLT.V240fpfix244.Rules;

/// <summary>2.4 FPFIX24-4: (P2) uses-global-census does not census a platform-library provider that sits in the project index, a project provider still fires;
/// (D5) a circular-uses message names at most 12 units then "and K more" (a 3-unit cycle is unchanged, the message is the cycle text);
/// (D6) the instability message says "nothing depends on it" only when Ca = 0. Fixtures tests\lint-project\fpfix244\census and \inst; the
/// cycles are generated into the scratch folder. Category v240fpfix244.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check: index, then one check per assertion.</summary>
  [TestFixture]
  [Category('v240fpfix244')]
  TDLTV240Fpfix244Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures, lints them and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V240Fpfix244Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CMaxCapped = 700;
  CIds: array[0..9] of string = (
    'fixture index built',
    'census: a project provider still fires (positive control)',
    'census: a platform-library provider is not censused',
    'circular-uses: the 3-unit cycle message is unchanged (all units named, no cap text)',
    'circular-uses: the 3-unit message is the cycle text',
    'circular-uses: the 14-unit message names 12 units and "and 2 more"',
    'circular-uses: the 14-unit message does not name the 13th unit',
    'circular-uses: the 14-unit message is the cycle text and short',
    'instability: Ca=1 does not say nothing depends on it',
    'instability: Ca=0 keeps "nothing depends on it" (positive control)');

/// <summary>Writes a cycle of pCount units named pPrefix + 2-digit number, each using the next in the implementation section.</summary>
procedure PutRing(pFx: TC4Fx; const pPrefix: string; pCount: Integer);
begin
  for var I: Integer:= 1 to pCount do
  begin
    var Nm: string:= pPrefix + Format('%.2d', [I]);
    var Nx: string:= pPrefix + Format('%.2d', [(I mod pCount) + 1]);
    pFx.Put('ring\' + Nm + '.pas', 'unit ' + Nm + ';'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  ' + Nx + ';'#13#10#13#10'end.'#13#10);
  end;
end;

/// <summary>The first finding of pRule whose message contains pText.</summary>
function Pick(const pAll: TArray<TTwinFind>; const pRule, pText: string; out pFind: TTwinFind): Boolean;
begin
  Result:= False;
  pFind:= Default(TTwinFind);
  for var F: TTwinFind in pAll do
  begin
    if SameText(F.Rule, pRule) and F.Msg.Contains(pText) then
    begin
      pFind:= F;
      Exit(True);
    end;
  end;
end;

procedure TDLTV240Fpfix244Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240fpfix244');
  try
    var Root: string:= TDLPaths.Repo('tests\lint-project\fpfix244');
    for var Rel: string in ['census\uHost.pas', 'census\uReader.pas', 'census\uLibReader.pas',
        'census\Embarcadero\Studio\37.0\source\RTL\SYS\System.LibGlobals.pas'] do
    begin
      Fx.Put('src\' + Rel, TFile.ReadAllText(Root + '\' + Rel, TEncoding.ASCII));
    end;
    Fx.Put('src\inst\uInst.pas', TFile.ReadAllText(Root + '\inst\uInst.pas', TEncoding.ASCII));
    PutRing(Fx, 'Tri', 3);
    PutRing(Fx, 'Rng', 14);
    Fx.Put('empty.json', '{}');
    var Db: string:= Fx.P('f.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    TT3.Go(Fx, ['index', Fx.P('ring'), '--db', Db]);
    FRec.Add(CIds[0], TFile.Exists(Db), 'no db');
    var A: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--config',
      Fx.P('empty.json'), '--rule', 'uses-global-census,circular-uses', '--json', '--quiet']).StdOut);
    var Cnt: Integer:= 0;
    for var F: TTwinFind in A do
    begin
      if SameText(F.Rule, 'uses-global-census') and SameText(F.FileName, 'uReader.pas') then
      begin
        Inc(Cnt);
      end;
    end;
    FRec.Add(CIds[1], Cnt = 1, Format('uReader findings=%d', [Cnt]));
    Cnt:= 0;
    for var F: TTwinFind in A do
    begin
      if SameText(F.Rule, 'uses-global-census') and SameText(F.FileName, 'uLibReader.pas') then
      begin
        Inc(Cnt);
      end;
    end;
    FRec.Add(CIds[2], Cnt = 0, Format('uLibReader findings=%d', [Cnt]));
    var T: TTwinFind;
    var Got: Boolean:= Pick(A, 'circular-uses', 'among 3 units', T);
    FRec.Add(CIds[3], Got and T.Msg.Contains('Tri01 -> Tri02 -> Tri03') and (not T.Msg.Contains(' more')), T.Msg);
    FRec.Add(CIds[4], Got and T.Msg.StartsWith('Circular unit dependency among 3 units: '), T.Msg);
    var R: TTwinFind;
    Got:= Pick(A, 'circular-uses', 'among 14 units', R);
    FRec.Add(CIds[5], Got and R.Msg.Contains('Rng12') and R.Msg.Contains('and 2 more'), R.Msg);
    FRec.Add(CIds[6], Got and (not R.Msg.Contains('Rng13')) and (not R.Msg.Contains('Rng14')), R.Msg);
    FRec.Add(CIds[7], Got and R.Msg.StartsWith('Circular unit dependency among 14 units: ') and (Length(R.Msg) < CMaxCapped), R.Msg);
    var I: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--config',
      Fx.P('empty.json'), '--enable', 'instability', '--rule', 'instability', '--json', '--quiet']).StdOut);
    var Hub: TTwinFind;
    Got:= Pick(I, 'instability', 'Unstable: THubUnstable ', Hub);
    FRec.Add(CIds[8], Got and Hub.Msg.Contains('Ca=1') and (not Hub.Msg.Contains('nothing depends on it')), Hub.Msg);
    var Lone: TTwinFind;
    Got:= Pick(I, 'instability', 'Unstable: TLoneUnstable ', Lone);
    FRec.Add(CIds[9], Got and Lone.Msg.Contains('Ca=0') and Lone.Msg.Contains('nothing depends on it'), Lone.Msg);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240Fpfix244Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240Fpfix244Test.T1V240Fpfix244Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V240Fpfix244Check', CIds);
  TDUnitX.RegisterTestFixture(TDLTV240Fpfix244Test);

end.