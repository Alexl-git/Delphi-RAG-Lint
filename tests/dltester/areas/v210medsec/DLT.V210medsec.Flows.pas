unit DLT.V210medsec.Flows;

/// <summary>The data-flow half of the v210medsec rules: taint-path-traversal for a file name taken from an archive entry or
/// an upload (CWE-22 / CWE-434), taint-mail-header for request text in a mail header (CWE-93).</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own with stand-ins for the RTL units, then
/// lint-all runs with an empty config. A line marked HIT must carry the rule; every other line must not: the unmarked
/// lines are the safe forms (last path part only, folder test before use, checked by a helper, literal entry name).
/// Category v210medsec.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of one data-flow rule against the HIT marks of its fixture.</summary>
  [TestFixture]
  [Category('v210medsec')]
  TDLTV210MedsecFlowsTest = class
  public
    /// <summary>The rule reports exactly the HIT lines of the fixture unit.</summary>
    /// <param name="pFolder">Folder under tests\lint-project.</param>
    /// <param name="pUnit">The unit with the HIT marks.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pCount">Number of HIT marks, so an emptied fixture fails.</param>
    [Test]
    [TestCase('ArchiveAndUpload', 'medsec-path,uMedsecPath,taint-path-traversal,6')]
    [TestCase('MailHeader', 'medsec-mail,uMedsecMail,taint-mail-header,6')]
    procedure ReportsHitLinesOnly(const pFolder, pUnit, pRule: string; pCount: Integer);
  end;

implementation

// positive-control: taint-mail-header

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE_ROOT = 'tests\lint-project\';
  HIT_MARK = '// HIT';
  SHOWN_CHARS = 200;

/// <summary>The sorted, comma-joined lines of pRule in unit pUnit of a lint-all --json answer (a bare array).</summary>
function RuleLines(const pJson, pUnit, pRule: string): string;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
    try
      Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
      for var F: TJSONValue in TJSONArray(Doc) do
        if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith(pUnit + '.pas', True) then
          Lines.Add(F.GetValue<Integer>('start_line', 0));
    finally
      Doc.Free;
    end;
    Lines.Sort;
    Result:= '';
    for var L: Integer in Lines do
      Result:= Result + IntToStr(L) + ',';
  finally
    Lines.Free;
  end;
end;

// positive-control: taint-path-traversal
// positive-control: taint-mail-header
procedure TDLTV210MedsecFlowsTest.ReportsHitLinesOnly(const pFolder, pUnit, pRule: string; pCount: Integer);
begin
  var Work: string:= TDLWorkDir.New('v210medsec');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.Copy(TDLPaths.Repo(FIXTURE_ROOT + pFolder), Src);
    var Cfg: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db], Work);
    var Want: string:= '';
    var Marked: Integer:= 0;
    var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, pUnit + '.pas'));
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(HIT_MARK) then
      begin
        Want:= Want + IntToStr(I + 1) + ',';
        Inc(Marked);
      end;
    Assert.AreEqual(pCount, Marked, 'fixture marks');
    var R: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Db, '--json', '--quiet', '--config', Cfg, '--rules-dir',
      TDLPaths.Repo('rules'), '--rule', pRule], Work);
    Assert.AreEqual(Want, RuleLines(R.StdOut, pUnit, pRule), pRule + ': finding lines vs HIT lines; ' + R.StdErr);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210MedsecFlowsTest);

end.
