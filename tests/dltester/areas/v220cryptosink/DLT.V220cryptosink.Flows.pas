unit DLT.V220cryptosink.Flows;

/// <summary>taint-weak-crypto: request text that picks a cipher or digest (CWE-327) or decides a certificate check
/// (CWE-295).</summary>
/// <remarks>The fixture folder tests\lint-project\cryptosink is indexed on its own with stand-ins for the RTL, Indy and
/// Windows units, then lint-all runs with an empty config. A line marked HIT must carry the rule; every other line must
/// not: a fixed algorithm name, a desktop user's choice, an unrelated WinHTTP option, an out parameter of a routine that
/// is no certificate handler. The rule ships OFF: without --rule it never reports. Category v220cryptosink.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines, CWE texts and the default state of taint-weak-crypto.</summary>
  [TestFixture]
  [Category('v220cryptosink')]
  TDLTV220CryptosinkFlowsTest = class
  public
    /// <summary>The rule reports exactly the HIT lines of uCryptoSink (ten: three CWE-327 families, four CWE-295
    /// families), and none of the guarded negatives.</summary>
    [Test]
    procedure ReportsHitLinesOnly;
    /// <summary>A cipher-name sink says CWE-327 and a certificate sink says CWE-295.</summary>
    [Test]
    procedure NamesTheCwePerFamily;
    /// <summary>lint-all without --rule reports no taint-weak-crypto finding (the rule ships OFF).</summary>
    [Test]
    procedure OffByDefault;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE    = 'tests\lint-project\cryptosink';
  UNIT_NAME  = 'uCryptoSink';
  RULE_ID    = 'taint-weak-crypto';
  HIT_MARK   = '// HIT';
  HIT_COUNT  = 10;
  SHOWN_CHARS = 200;
  { fixture lines: the CipherList write and the Accepted out parameter of ValidateCert }
  LINE_CIPHER = 43;
  LINE_ACCEPT = 100;

/// <summary>The findings of pRule in unit UNIT_NAME of a lint-all --json answer (a bare array): line -> message.</summary>
function RuleFindings(const pJson, pRule: string): TDictionary<Integer, string>;
begin
  Result:= TDictionary<Integer, string>.Create;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
      if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith(UNIT_NAME + '.pas', True) then
        Result.AddOrSetValue(F.GetValue<Integer>('start_line', 0), F.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

/// <summary>Indexes the fixture into a new work folder and runs lint-all; pOnlyRule = True adds --rule RULE_ID.</summary>
function LintFixture(const pWork: string; pOnlyRule: Boolean): string;
begin
  var Src: string:= TPath.Combine(pWork, 'src');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Src);
  var Cfg: string:= TPath.Combine(pWork, 'empty.json');
  TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
  var Db: string:= TPath.Combine(pWork, 'm.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db], pWork);
  var Args: TArray<string>:= ['lint-all', '--db', Db, '--json', '--quiet', '--config', Cfg, '--rules-dir', TDLPaths.Repo('rules')];
  if pOnlyRule then Args:= Args + ['--rule', RULE_ID];
  var R: TDLRunResult:= TDLEngine.Run(Args, pWork);
  Result:= R.StdOut;
end;

// positive-control: taint-weak-crypto
procedure TDLTV220CryptosinkFlowsTest.ReportsHitLinesOnly;
begin
  var Work: string:= TDLWorkDir.New('v220cryptosink');
  try
    var Marks: TArray<string>:= nil;
    var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + UNIT_NAME + '.pas'));
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(HIT_MARK) then Marks:= Marks + [IntToStr(I + 1)];
    Assert.AreEqual<Integer>(HIT_COUNT, Length(Marks), 'fixture marks');
    var Want: string:= string.Join(',', Marks);
    var Found: TDictionary<Integer, string>:= RuleFindings(LintFixture(Work, True), RULE_ID);
    try
      var Lines: TArray<Integer>:= Found.Keys.ToArray;
      TArray.Sort<Integer>(Lines);
      var Got: TArray<string>:= nil;
      SetLength(Got, Length(Lines));
      for var L: Integer:= 0 to High(Lines) do Got[L]:= IntToStr(Lines[L]);
      Assert.AreEqual(Want, string.Join(',', Got), RULE_ID + ': finding lines vs HIT lines');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV220CryptosinkFlowsTest.NamesTheCwePerFamily;
begin
  var Work: string:= TDLWorkDir.New('v220cryptosink');
  try
    var Found: TDictionary<Integer, string>:= RuleFindings(LintFixture(Work, True), RULE_ID);
    try
      var Msg: string;
      Assert.IsTrue(Found.TryGetValue(LINE_CIPHER, Msg), 'cipher list line reported');
      Assert.Contains(Msg, 'CWE-327', 'cipher list message');
      Assert.IsTrue(Found.TryGetValue(LINE_ACCEPT, Msg), 'Accepted line reported');
      Assert.Contains(Msg, 'CWE-295', 'Accepted message');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV220CryptosinkFlowsTest.OffByDefault;
begin
  var Work: string:= TDLWorkDir.New('v220cryptosink');
  try
    var Found: TDictionary<Integer, string>:= RuleFindings(LintFixture(Work, False), RULE_ID);
    try
      Assert.AreEqual<Integer>(0, Found.Count,RULE_ID + ' must not run unless named with --rule');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV220CryptosinkFlowsTest);

end.