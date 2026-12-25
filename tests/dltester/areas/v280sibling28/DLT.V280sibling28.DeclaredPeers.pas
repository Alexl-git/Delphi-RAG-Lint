unit DLT.V280sibling28.DeclaredPeers;

/// <summary>2.8 SIBLING28: the findings of a project do not depend on which other databases lie in the folder of its index.
/// Only a declared project is asked about a shared unit: one of the same project group, one the unit's dl:shared header
/// names, one given with --shared-db. (Manifest sections: areas t4fs11 and v250unusedxproj25.) The run names every index
/// it asked, with the number of answers "used there", and every declared index it could not open.</summary>
/// <remarks>Common.pas exports UsedByA, UsedByB and UsedByNone; AppA calls the first, AppB the second. Category v280sibling28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One project linted beside different sets of other databases.</summary>
  [TestFixture]
  [Category('v280sibling28')]
  TDLTV280sibling28DeclaredPeersTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the projects and lints AppA once per case.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280sibling28Check(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common;

const
  RULE_UPS   = 'unused-public-symbol';
  ONLY_B     = 'UsedByB';
  NOBODY     = 'UsedByNone';
  NOTE_ASKED = 'shared units were also judged by';
  NOTE_SHUT  = 'could not be opened';
  CUT_SIZE   = 8192; { a database cut inside its first pages }
  CT_COMMON  = '''
    unit Common;%s

    interface

    procedure UsedByA;
    procedure UsedByB;
    procedure UsedByNone;

    implementation

    procedure UsedByA;
    begin
    end;

    procedure UsedByB;
    begin
    end;

    procedure UsedByNone;
    begin
    end;

    end.
    ''';
  CT_PROGRAM = '''
    program %s;

    uses
      Common in '..\%s\Common.pas';

    begin
      %s;
    end.
    ''';
  CT_DPROJ = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
    <PropertyGroup><MainSource>%s.dpr</MainSource></PropertyGroup>
    <ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>
    <DCCReference Include="..\%s\Common.pas"/></ItemGroup>
    </Project>
    ''';
  CT_GROUP = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
    <ItemGroup><Projects Include="AppA\AppA.dproj"/><Projects Include="AppB\AppB.dproj"/></ItemGroup>
    </Project>
    ''';
  IDS: array[0..11] of string = (
    'S1 alone: UsedByB and UsedByNone are reported',
    'S2 AppB in the folder, not declared: the findings are those of S1',
    'S3 AppB in the folder, not declared: no index is named as asked',
    'S4 a stale AppB in the folder, not declared: the findings are those of S1, nothing is withheld',
    'G1 AppB of the same project group: UsedByB is not reported, UsedByNone is',
    'G2 AppB of the same project group: named as asked, with one use',
    'G3 the index of a group project cannot be opened: named',
    'H1 AppB named on the dl:shared header: UsedByB is not reported, UsedByNone is',
    'H2 AppB named on the dl:shared header: named as asked',
    'H3 a database the header does not name is not asked',
    'D1 --shared-db AppB: UsedByB is not reported, UsedByNone is',
    'D2 --shared-db AppB: named as asked');

type
  /// <summary>What one lint-all said.</summary>
  TRun = record
    Rows  : string;  { the names in the unused-public-symbol findings, comma-separated, in report order }
    StdErr: string;
  end;

function ReportedNames(const pJson: string): string;
begin
  Result:= '(no JSON array)';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if not Assigned(Doc) then Exit;
  try
    if Doc is not TJSONArray then Exit;
    var Found: TArray<string>:= [];
    for var Row: TJSONValue in TJSONArray(Doc) do
    begin
      if not SameText(Row.GetValue<string>('rule', ''), RULE_UPS) then Continue;
      for var Name: string in ['UsedByA', ONLY_B, NOBODY] do
        if ContainsText(Row.GetValue<string>('message', ''), 'routine ' + Name + ' ') then Found:= Found + [Name + ','];
    end;
    Result:= string.Join('', Found);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV280sibling28DeclaredPeersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v280sibling28');
  try
    { two trees: 'plain' has no declaration, 'named' has a header that names AppA and AppB }
    var Put: TProc<string, string>:= procedure(pTree, pHeader: string)
      begin
        Fx.Put(pTree + '\lib\Common.pas', Format(CT_COMMON, [pHeader]));
        for var App: string in ['AppA', 'AppB', 'AppC'] do
        begin
          var Dir: string:= pTree + '\' + App + '\' + App;
          Fx.Put(Dir + '.dpr', Format(CT_PROGRAM, [App, 'lib', (if App = 'AppA' then 'UsedByA' else ONLY_B)]));
          Fx.Put(Dir + '.dproj', Format(CT_DPROJ, [App, 'lib']));
          var R: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Fx.P(Dir + '.dproj'), '--db', Fx.P(pTree + '\db\' + App + '.sqlite')], True);
          Assert.AreEqual(0, R.ExitCode, 'index ' + App + ' ' + R.Both);
        end;
      end;
    var Beside: TFunc<string, string, string, string>:= function(pCase, pTree, pOther: string): string
      begin
        TDirectory.CreateDirectory(Fx.P(pCase));
        Result:= Fx.P(pCase + '\AppA.sqlite');
        TFile.Copy(Fx.P(pTree + '\db\AppA.sqlite'), Result, True);
        if pOther <> '' then TFile.Copy(Fx.P(pTree + '\db\' + pOther + '.sqlite'), Fx.P(pCase + '\' + pOther + '.sqlite'), True);
      end;
    var Lint: TFunc<string, TArray<string>, TRun>:= function(pDb: string; pMore: TArray<string>): TRun
      begin
        var Args: TArray<string>:= ['lint-all', '--db', pDb, '--rule', RULE_UPS, '--json', '--no-stand-down'];
        var R: TDLProcResult:= TT3.Go(Fx, Args + pMore, True);
        Result.Rows  := ReportedNames(R.StdOut);
        Result.StdErr:= R.StdErr;
      end;
    var Alone: string:= ONLY_B + ',' + NOBODY + ',';
    var Check: TProc<string, TRun, string>:= procedure(pId: string; pRun: TRun; pRows: string)
      begin
        FRec.Add(pId, pRun.Rows = pRows, pRun.Rows + ' | ' + pRun.StdErr);
      end;

    Put('plain', '');
    Put('named', '   // dl:shared AppA, AppB');
    Check(IDS[0], Lint(Beside('alone', 'plain', ''), nil), Alone);
    var Near: TRun:= Lint(Beside('near', 'plain', 'AppB'), nil);
    Check(IDS[1], Near, Alone);
    FRec.Add(IDS[2], not ContainsText(Near.StdErr, NOTE_ASKED), Near.StdErr);

    Fx.Put('plain\Group.groupproj', CT_GROUP);
    var Group: TRun:= Lint(Beside('group', 'plain', 'AppB'), nil);
    Check(IDS[4], Group, NOBODY + ',');
    FRec.Add(IDS[5], ContainsText(Group.StdErr, NOTE_ASKED + ' 1 other index: appb (used there: 1)'), Group.StdErr);
    var ShutDb: string:= Beside('shut', 'plain', 'AppB');
    var Whole: TBytes:= TFile.ReadAllBytes(Fx.P('shut\AppB.sqlite'));
    TFile.WriteAllBytes(Fx.P('shut\AppB.sqlite'), Copy(Whole, 0, CUT_SIZE));
    var Shut: TRun:= Lint(ShutDb, nil);
    FRec.Add(IDS[6], (Shut.Rows = Alone) and ContainsText(Shut.StdErr, 'appb') and ContainsText(Shut.StdErr, NOTE_SHUT), Shut.Rows + ' | ' + Shut.StdErr);
    TFile.Delete(Fx.P('plain\Group.groupproj'));

    var Header: TRun:= Lint(Beside('header', 'named', 'AppB'), nil);
    Check(IDS[7], Header, NOBODY + ',');
    FRec.Add(IDS[8], ContainsText(Header.StdErr, NOTE_ASKED + ' 1 other index: appb'), Header.StdErr);
    TFile.Copy(Fx.P('named\db\AppC.sqlite'), Fx.P('header\AppC.sqlite'));
    var Third: TRun:= Lint(Fx.P('header\AppA.sqlite'), nil);
    FRec.Add(IDS[9], (Third.Rows = Header.Rows) and not ContainsText(Third.StdErr, 'appc'), Third.Rows + ' | ' + Third.StdErr);

    var Given: TRun:= Lint(Beside('given', 'plain', ''), ['--shared-db', Fx.P('plain\db\AppB.sqlite')]);
    Check(IDS[10], Given, NOBODY + ',');
    FRec.Add(IDS[11], ContainsText(Given.StdErr, NOTE_ASKED + ' 1 other index: appb'), Given.StdErr);

    Fx.Put('plain\AppB\AppB.dpr', Format(CT_PROGRAM, ['AppB', 'lib', ONLY_B]) + '// changed after the index' + sLineBreak);
    TFile.SetLastWriteTime(Fx.P('plain\AppB\AppB.dpr'), Now + 1);
    Check(IDS[3], Lint(Beside('stale', 'plain', 'AppB'), nil), Alone);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV280sibling28DeclaredPeersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280sibling28DeclaredPeersTest.V280sibling28Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V280sibling28Check', IDS);
  TDUnitX.RegisterTestFixture(TDLTV280sibling28DeclaredPeersTest);

end.
