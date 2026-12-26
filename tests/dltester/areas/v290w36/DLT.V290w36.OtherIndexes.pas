unit DLT.V290w36.OtherIndexes;

/// <summary>2.9 W3-6: a lint-all that asked the indexes of other projects says so in its notices too, gives the same bytes whatever
/// the order of the project group, and asks none with --shared-db none.</summary>
/// <remarks>Common.pas exports UsedByA, UsedByB and UsedByNone; AppA calls the first, AppB and AppC the second.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One project linted beside different sets of other databases.</summary>
  [TestFixture]
  [Category('v290w36')]
  TDLTV290w36OtherIndexesTest = class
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
    procedure V290w36OtherIndexesCheck(const pId: string);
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
  USAGE_ERROR = 2;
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
  CT_WORKSPACE = '{"indexes":{"sections":[{"name":"AppA","projects":["t/AppA/AppA.dproj"],"db":"t/db/AppA.sqlite"},' +
    '{"name":"AppB","projects":["t/AppB/AppB.dproj"],"db":"t/db/AppB.sqlite"}]}}';
  CT_GROUP = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
    <ItemGroup>%s</ItemGroup>
    </Project>
    ''';
  ROW_OTHER = 'other-project-indexes';
  IDS: array[0..11] of string = (
    'J1 no other project: no row other-project-indexes',
    'J2 a group project that uses the symbol: the row names it, its file and one use',
    'J3 the row is a note: severity info, no file; the --notices-in-findings document does not have it',
    'J4 an index that cannot be opened: left out, not-opened',
    'J5 a stale index: left out, not-current, and named on stderr',
    'O1 the group lists AppB, AppC or AppC, AppB: the same JSON',
    'O2 the group lists AppB, AppC or AppC, AppB: the same stderr',
    'N1 --shared-db none: the findings are those without other projects',
    'N2 --shared-db none: the row and stderr say that none was asked',
    'N3 --shared-db none with another --shared-db: refused, exit 2',
    'C1 the workspace file declares AppB: it is asked',
    'C2 --config with a file that declares no project: the row and stderr name AppB as not asked');
type
  /// <summary>What one lint-all said.</summary>
  TRun = record
    Rows  : string;  { the names in the unused-public-symbol findings, comma-separated, in report order }
    Row   : string;  { the JSON of the notice other-project-indexes, '' without one }
    StdOut: string;
    StdErr: string;
    Code  : Integer;
  end;

procedure ReadRows(const pJson: string; var pRun: TRun);
begin
  pRun.Rows:= '(no JSON array)';
  pRun.Row := '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if not Assigned(Doc) then Exit;
  try
    if Doc is not TJSONArray then Exit;
    pRun.Rows:= '';
    for var Row: TJSONValue in TJSONArray(Doc) do
    begin
      if Row.GetValue<string>('rule', '') = ROW_OTHER then pRun.Row:= Row.ToJSON;
      if not SameText(Row.GetValue<string>('rule', ''), RULE_UPS) then Continue;
      for var Name: string in ['UsedByA', ONLY_B, NOBODY] do
        if ContainsText(Row.GetValue<string>('message', ''), 'routine ' + Name + ' ') then pRun.Rows:= pRun.Rows + Name + ',';
    end;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV290w36OtherIndexesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v290w36oi');
  try
    Fx.Put('t\lib\Common.pas', Format(CT_COMMON, ['']));
    for var App: string in ['AppA', 'AppB', 'AppC'] do
    begin
      var Dir: string:= 't\' + App + '\' + App;
      Fx.Put(Dir + '.dpr', Format(CT_PROGRAM, [App, 'lib', (if App = 'AppA' then 'UsedByA' else ONLY_B)]));
      Fx.Put(Dir + '.dproj', Format(CT_DPROJ, [App, 'lib']));
      var R: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Fx.P(Dir + '.dproj'), '--db', Fx.P('t\db\' + App + '.sqlite')], True);
      Assert.AreEqual(0, R.ExitCode, 'index ' + App + ' ' + R.Both);
    end;
    var Group: TProc<string>:= procedure(pApps: string)
      begin
        var Items: TArray<string>:= [];
        for var App: string in pApps.Split([',']) do Items:= Items + [Format('<Projects Include="%s\%0:s.dproj"/>', [App])];
        Fx.Put('t\Group.groupproj', Format(CT_GROUP, [string.Join('', Items)]));
      end;
    var Plain: TFunc<TArray<string>, TRun>:= function(pMore: TArray<string>): TRun
      begin
        var R: TDLProcResult:= TT3.Go(Fx, TArray<string>.Create('lint-all', '--db', Fx.P('t\db\AppA.sqlite'), '--rule', RULE_UPS, '--json',
          '--no-stand-down') + pMore, True);
        ReadRows(R.StdOut, Result);
        Result.StdOut:= R.StdOut;
        Result.StdErr:= R.StdErr;
        Result.Code  := R.ExitCode;
      end;
    var Lint: TFunc<TArray<string>, TRun>:= function(pMore: TArray<string>): TRun
      begin
        var Notices: string:= Fx.P('notices.json');
        if TFile.Exists(Notices) then TFile.Delete(Notices);
        Result:= Plain(pMore + ['--notices-file', Notices]);
        var Rows: string:= Result.Rows;
        if TFile.Exists(Notices) then ReadRows(TFile.ReadAllText(Notices), Result);
        Result.Rows:= Rows;
      end;
    var Add: TProc<Integer, Boolean, TRun>:= procedure(pId: Integer; pOk: Boolean; pRun: TRun)
      begin
        FRec.Add(IDS[pId], pOk, Format('exit %d, %s | %s | %s', [pRun.Code, pRun.Rows, pRun.Row, pRun.StdErr]));
      end;

    var Alone: TRun:= Lint(nil);
    Add(0, (Alone.Rows = ONLY_B + ',' + NOBODY + ',') and (Alone.Row = ''), Alone);

    Group('AppA,AppB');
    var One: TRun:= Lint(nil);
    Add(1, (One.Rows = NOBODY + ',') and One.Row.Contains('"used":[{"name":"appb","db":') and One.Row.Contains('AppB.sqlite","used_there":1}]') and
      One.Row.Contains('"left_out":[]'), One);
    var Bare: TRun:= Plain(['--notices-in-findings']);
    Add(2, One.Row.Contains('"severity":"info","file_path":""') and (One.Code = Bare.Code) and (Bare.Rows = One.Rows) and (Bare.Row = ''), Bare);

    Group('AppA,AppB,AppC');
    var First: TRun:= Lint(nil);
    Group('AppC,AppB,AppA');
    var Second: TRun:= Lint(nil);
    Add(5, (First.StdOut = Second.StdOut) and (First.Row = Second.Row) and (First.Row <> ''), Second);
    Add(6, (First.StdErr = Second.StdErr) and (First.StdErr <> ''), Second);

    var Off: TRun:= Lint(['--shared-db', 'none']);
    Add(7, Off.Rows = Alone.Rows, Off);
    Add(8, Off.Row.Contains('"used":[],"left_out":[]') and ContainsText(Off.StdErr, '--shared-db none'), Off);
    var Both: TRun:= Lint(['--shared-db', 'none', '--shared-db', Fx.P('t\db\AppB.sqlite')]);
    Add(9, Both.Code = USAGE_ERROR, Both);

    TFile.Delete(Fx.P('t\Group.groupproj'));
    Fx.Put('.drag-lint.json', CT_WORKSPACE);
    var Declared: TRun:= Lint(nil);
    Add(10, (Declared.Rows = NOBODY + ',') and Declared.Row.Contains('"name":"appb"'), Declared);
    Fx.Put('lint.json', '{}');
    var Hidden: TRun:= Lint(['--config', Fx.P('lint.json')]);
    Add(11, (Hidden.Rows = Alone.Rows) and Hidden.Row.Contains('"left_out":[{"name":"appb","reason":"not-declared"') and
      ContainsText(Hidden.StdErr, 'appb') and ContainsText(Hidden.StdErr, '--config'), Hidden);
    TFile.Delete(Fx.P('.drag-lint.json'));

    Group('AppA,AppB');
    var Whole: TBytes:= TFile.ReadAllBytes(Fx.P('t\db\AppB.sqlite'));
    TFile.WriteAllBytes(Fx.P('t\db\AppB.sqlite'), Copy(Whole, 0, CUT_SIZE));
    var Shut: TRun:= Lint(nil);
    Add(3, Shut.Row.Contains('"left_out":[{"name":"appb","reason":"not-opened"'), Shut);
    TFile.WriteAllBytes(Fx.P('t\db\AppB.sqlite'), Whole);

    Fx.Put('t\AppB\AppB.dpr', Format(CT_PROGRAM, ['AppB', 'lib', ONLY_B]) + '// changed after the index' + sLineBreak);
    TFile.SetLastWriteTime(Fx.P('t\AppB\AppB.dpr'), Now + 1);
    var Stale: TRun:= Lint(nil);
    Add(4, Stale.Row.Contains('"left_out":[{"name":"appb","reason":"not-current"') and ContainsText(Stale.StdErr, 'appb'), Stale);
  finally
    Fx.Free;
  end;
end;
procedure TDLTV290w36OtherIndexesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290w36OtherIndexesTest.V290w36OtherIndexesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V290w36OtherIndexesCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV290w36OtherIndexesTest);

end.
