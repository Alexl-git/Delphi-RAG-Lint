unit DLT.V270instdoc27.RetiredRules;

/// <summary>The engine names retired shipped rule files left in a rules folder (a zip unpacked over an older
/// one): once, on stderr, never on stdout, only for the shipped content, and it deletes nothing.</summary>
/// <remarks>Black box: the engine is SPAWNED, so stderr and stdout are the real streams and "once per process" is
/// not disturbed by other tests. fixtures\ holds the two files as 2.5.0 shipped them. Category v270instdoc27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Retired rule files.</summary>
  [TestFixture]
  [Category('v270instdoc27')]
  TDLV270RetiredRulesTest = class
  public
    /// <summary>Both shipped files are named in one notice on stderr; stdout stays the JSON array; files stay.</summary>
    [Test] procedure ShippedRetiredFilesAreNamedOnce;
    /// <summary>The same content with CRLF line ends is still the shipped file.</summary>
    [Test] procedure CrLfCopyIsRecognised;
    /// <summary>A user's own file of a retired name is not named.</summary>
    [Test] procedure OwnFileOfTheSameNameIsNotNamed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  NOTICE = 'retired rule file';
  STEM = 'type-alias-not-distinct';
  FIXTURES = 'tests\dltester\areas\v270instdoc27\fixtures\';
  SOURCE = 'unit U;'#13#10'interface'#13#10'type'#13#10'  TId = Integer;'#13#10'implementation'#13#10'end.'#13#10;

/// <summary>Plants the pair under pDir\rules (the text passed through pEdit) and lints one unit.</summary>
function LintWith(const pDir: string; const pEdit: TFunc<string, string>): TDLProcResult;
var
  Rules: string;
  Ext: string;
  Content: string;
begin
  Rules := TPath.Combine(pDir, 'rules');
  TDirectory.CreateDirectory(Rules);
  for Ext in TArray<string>.Create('.scm', '.json') do
  begin
    Content := TFile.ReadAllText(TDLPaths.Repo(FIXTURES + STEM + Ext)).Replace(#13#10, #10);
    TFile.WriteAllBytes(TPath.Combine(Rules, STEM + Ext), TEncoding.UTF8.GetBytes(pEdit(Content)));
  end;
  TFile.WriteAllText(TPath.Combine(pDir, 'U.pas'), SOURCE, TEncoding.ASCII);
  Result := TDLProcess.Run(TDLPaths.EngineExe, ['lint', TPath.Combine(pDir, 'U.pas'), '--json', '--rules-dir', Rules], pDir);
end;

function Count(const pText, pPart: string): Integer;
begin
  Result := (Length(pText) - Length(pText.Replace(pPart, ''))) div Length(pPart);
end;

procedure AssertJsonArray(const pStdOut: string);
var
  Value: TJSONValue;
begin
  Value := TJSONObject.ParseJSONValue(pStdOut.Trim);
  try
    Assert.IsTrue(Value is TJSONArray, 'stdout is not the JSON array: ' + pStdOut);
  finally
    Value.Free;
  end;
end;

procedure TDLV270RetiredRulesTest.ShippedRetiredFilesAreNamedOnce;
var
  Run: TDLProcResult;
  Folder: string;
  Rules: string;
begin
  Folder := TDLTemp.NewTestDir('v270instdoc27', 'named');
  Rules := TPath.Combine(Folder, 'rules');
  Run := LintWith(Folder, function(pText: string): string begin Result := pText; end);
  Assert.AreEqual(1, Count(Run.StdErr, NOTICE), Run.StdErr);
  Assert.Contains(Run.StdErr, STEM + '.scm');
  Assert.Contains(Run.StdErr, STEM + '.json');
  Assert.Contains(Run.StdErr, Rules);
  Assert.DoesNotContain(Run.StdOut, NOTICE);
  AssertJsonArray(Run.StdOut);
  Assert.IsTrue(TFile.Exists(TPath.Combine(Rules, STEM + '.scm')), 'the .scm was deleted');
  Assert.IsTrue(TFile.Exists(TPath.Combine(Rules, STEM + '.json')), 'the .json was deleted');
end;

procedure TDLV270RetiredRulesTest.CrLfCopyIsRecognised;
var
  Run: TDLProcResult;
begin
  Run := LintWith(TDLTemp.NewTestDir('v270instdoc27', 'crlf'),
    function(pText: string): string begin Result := pText.Replace(#10, #13#10); end);
  Assert.AreEqual(1, Count(Run.StdErr, NOTICE), Run.StdErr);
end;

procedure TDLV270RetiredRulesTest.OwnFileOfTheSameNameIsNotNamed;
var
  Run: TDLProcResult;
begin
  Run := LintWith(TDLTemp.NewTestDir('v270instdoc27', 'own'),
    function(pText: string): string
    begin
      Result := if pText.StartsWith('{') then pText.TrimRight + ' ' else pText + #10'; my own change'#10;
    end);
  Assert.DoesNotContain(Run.StdErr, NOTICE);
  AssertJsonArray(Run.StdOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270RetiredRulesTest);

end.
