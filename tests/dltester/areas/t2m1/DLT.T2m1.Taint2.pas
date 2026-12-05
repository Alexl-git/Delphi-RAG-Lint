unit DLT.T2m1.Taint2;

/// <summary>Twin of run_v156_TAINT2.ps1: the built-in taint rows (no --config) fire for XPath/LDAP sinks (taint-command-injection) and the G-14 ids taint-deserialization, taint-html-output, taint-log over tests\lint-project\taint156b; negatives, taint-log OFF by default.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_TAINT2.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Taint2Test = class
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
    procedure M1Taint2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils;

type
  /// <summary>One expected positive finding: the rule and the source text that locates its line.</summary>
  TPos = record
    /// <summary>Rule id.</summary>
    Rule: string;
    /// <summary>Text of the fixture line.</summary>
    Needle: string;
    /// <summary>Short name of the sink.</summary>
    What: string;
  end;

const
  Wants: array[0..6] of TPos = (
    (Rule: 'taint-command-injection'; Needle: 'N.selectNodes(''//user[@name='' + ParamStr'; What: 'XPath selectNodes'),
    (Rule: 'taint-command-injection'; Needle: 'S.selectNode(''//user'; What: 'XPath selectNode'),
    (Rule: 'taint-command-injection'; Needle: 'ldap_search_s(nil, ''dc=x'', 2, ''(uid='' +'; What: 'LDAP ldap_search_s'),
    (Rule: 'taint-command-injection'; Needle: 'ADsOpenObject(''LDAP://'' +'; What: 'ADSI ADsOpenObject'),
    (Rule: 'taint-deserialization'; Needle: 'TJson.JsonToObject(GetEnvironmentVariable'; What: 'TJson.JsonToObject'),
    (Rule: 'taint-html-output'; Needle: 'R.Content:= ''<p>'' + GetEnvironmentVariable'; What: 'TWebResponse.Content'),
    (Rule: 'taint-log'; Needle: 'L.Info(''user '' + GetEnvironmentVariable'; What: 'TLogLogger.Info'));
  Negs: array[0..6] of string = (
    'selectNodes(''//user[@name=''''admin'''']'')',
    '''(uid=admin)''',  // dl:ok hardcoded-connection-string@feac -- REVIEWED 2026-12-04 DTEST2m: fixture needle text of the runner, not a connection
    'JsonToObject(''{}'')',
    '''<p>hello</p>''',
    'HTMLEscape(GetEnvironmentVariable',
    'HTTPEncode(GetEnvironmentVariable',
    'L.Info(''user logged in'')');

/// <summary>1-based number of the first line that contains the text; 0 when none does.</summary>
function LineWith(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;
procedure TDLT2m1Taint2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mtaint2');
  try
    Fx.CopyFixture('tests\lint-project\taint156b', 'fx');
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('fx\uTaint156b.pas'));
    TTwinKit.Eng(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]);
    var Common: TArray<string>:= ['lint-all', '--db', Fx.Db, '--quiet'];
    var All: TArray<TTwinFind>:= TTwinKit.RulePrefix(TTwinKit.Lint(Fx, Common + ['--enable', 'taint-log']), 'taint-');
    for var P: TPos in Wants do
    begin
      var Ln: Integer:= LineWith(Src, P.Needle);
      FRec.Add('positive ' + P.What, (Ln > 0) and (Length(TTwinKit.At(All, P.Rule, Ln)) = 1), 'line ' + IntToStr(Ln) + ' got ' + IntToStr(Length(TTwinKit.At(All, P.Rule, Ln))));
    end;
    for var I: Integer:= 0 to High(Negs) do
    begin
      var Ln: Integer:= LineWith(Src, Negs[I]);
      var N: Integer:= 0;
      for var F: TTwinFind in All do
        if F.Line = Ln then
          Inc(N);
      FRec.Add('negative ' + IntToStr(I), (Ln > 0) and (N = 0), 'line ' + IntToStr(Ln) + ' a finding fired: ' + IntToStr(N));
    end;
    FRec.Add('exactly the seven positives', Length(All) = 7, 'got ' + IntToStr(Length(All)));  // dl:ok magic-literal@95d5 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    var Def: TArray<TTwinFind>:= TTwinKit.RulePrefix(TTwinKit.Lint(Fx, Common), 'taint-');
    var Logs: Integer:= 0;
    for var F: TTwinFind in Def do
      if F.Rule = 'taint-log' then
        Inc(Logs);
    FRec.Add('taint-log is OFF by default', Logs = 0, 'fired without --enable');
    FRec.Add('default run keeps the six ON findings', Length(Def) = 6, 'got ' + IntToStr(Length(Def)));  // dl:ok magic-literal@15a5 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1Taint2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Taint2Test.M1Taint2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1Taint2Check', ['positive XPath selectNodes', 'positive XPath selectNode', 'positive LDAP ldap_search_s', 'positive ADSI ADsOpenObject', 'positive TJson.JsonToObject', 'positive TWebResponse.Content', 'positive TLogLogger.Info', 'negative 0', 'negative 1', 'negative 2', 'negative 3', 'negative 4', 'negative 5', 'negative 6', 'exactly the seven positives', 'taint-log is OFF by default', 'default run keeps the six ON findings']);
  TDUnitX.RegisterTestFixture(TDLT2m1Taint2Test);

end.