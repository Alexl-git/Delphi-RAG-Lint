unit DLT.V230smells23.Flows;

/// <summary>boolean-flag-parameter, primitive-obsession, too-many-bool-fields: the one-parameter converter, the RTL
/// mirror, the Result builder and the generator-header unit are silent; the controls still fire.</summary>
/// <remarks>The fixture folder tests\lint-project\smells23 is indexed on its own, then lint-all runs with an empty
/// config and the three rules enabled. A line marked "HIT rule" must carry that rule; every other line must carry none of
/// the three. Category v230smells23.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines per rule against the HIT marks.</summary>
  [TestFixture]
  [Category('v230smells23')]
  TDLTV230Smells23FlowsTest = class
  public
    /// <summary>The three rules report exactly the HIT lines of uSmells23 and nothing in uGenOrm23.</summary>
    [Test]
    procedure ReportsHitLinesOnly;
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
  FIXTURE     = 'tests\lint-project\smells23';
  RULES       = 'boolean-flag-parameter,primitive-obsession,too-many-bool-fields';
  HIT_MARK    = '// HIT ';
  SHOWN_CHARS = 200;

/// <summary>The sorted "file:rule:line" texts of the three rules in a lint-all --json answer (a bare array).</summary>
function Reported(const pJson: string): string;
begin
  var Got: TArray<string>:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
      if RULES.Contains(F.GetValue<string>('rule', '#')) then
        Got:= Got + [Format('%s:%s:%d', [TPath.GetFileName(F.GetValue<string>('file_path', '')),
          F.GetValue<string>('rule', ''), F.GetValue<Integer>('start_line', 0)])];
  finally
    Doc.Free;
  end;
  TArray.Sort<string>(Got);
  Result:= string.Join(',', Got);
end;

/// <summary>The sorted "file:rule:line" texts the HIT marks of the fixture unit promise.</summary>
function Wanted(const pUnit: string): string;
begin
  var Want: TArray<string>:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit));
  for var I: Integer:= 0 to High(Text) do
  begin
    var P: Integer:= Text[I].IndexOf(HIT_MARK);
    if P >= 0 then
      Want:= Want + [Format('%s:%s:%d', [pUnit, Text[I].Substring(P + Length(HIT_MARK)).Trim, I + 1])];
  end;
  Result:= string.Join(',', Want);
end;

// positive-control: boolean-flag-parameter, primitive-obsession, too-many-bool-fields
procedure TDLTV230Smells23FlowsTest.ReportsHitLinesOnly;
begin
  var Work: string:= TDLWorkDir.New('v230smells23');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.Copy(TDLPaths.Repo(FIXTURE), Src);
    var Cfg: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db], Work);
    var R: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Db, '--json', '--quiet', '--config', Cfg,
      '--rules-dir', TDLPaths.Repo('rules'), '--enable', RULES], Work);
    var Want: TArray<string>:= (Wanted('uSmells23.pas') + ',' + Wanted('uGenOrm23.pas')).Split([','], TStringSplitOptions.ExcludeEmpty);
    TArray.Sort<string>(Want);
    Assert.AreEqual(string.Join(',', Want), Reported(R.StdOut), 'finding lines vs HIT marks');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV230Smells23FlowsTest);

end.
