unit DLT.V312prec.EditorSyntax;

/// <summary>The language server publishes syntax-error as `lint` reports it: a setting that switches the rule off, a severity and a
/// dl:ok mark count (2.12).</summary>
/// <remarks>Category v312prec.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One unit with a missing bracket, published by TLspCompletion.BuildDiagnostics and reported by the engine.</summary>
  [TestFixture]
  [Category('v312prec')]
  TDLTV312EditorSyntaxTest = class
  strict private
    FWork: string;
    function Published(const AFolder, AMark, AConfig, ARule: string): string;
    function Reported(const AFolder: string): Integer;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: without a setting and a mark the error is published, with severity 1.</summary>
    [Test] procedure PublishedAsAnError;
    /// <summary>"disabled": ["syntax-error"] takes the finding out of the editor, as it does in `lint`.</summary>
    [Test] procedure ADisabledRuleIsSilent;
    /// <summary>"severity": {"syntax-error": "warning"} publishes severity 2.</summary>
    [Test] procedure TheSeverityOfTheSettingsCounts;
    /// <summary>A dl:ok mark on the line takes the finding out of the editor, as it does in `lint`.</summary>
    [Test] procedure AMarkedLineIsSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DRagLint.Lint.Linter,
  DRagLint.LSP.Completion;

const
  RULE = 'syntax-error';
  BAD_UNIT = 'unit uBad;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'procedure Go;'#13#10'begin'#13#10 +
    '  Writeln((1);%s'#13#10'end;'#13#10#13#10'end.'#13#10;

procedure TDLTV312EditorSyntaxTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312syntax');
end;

procedure TDLTV312EditorSyntaxTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The severities published for ARule, one digit each. }
function TDLTV312EditorSyntaxTest.Published(const AFolder, AMark, AConfig, ARule: string): string;
begin
  var Dir: string:= TPath.Combine(FWork, AFolder);
  TDirectory.CreateDirectory(Dir);
  var Path: string:= TPath.Combine(Dir, 'uBad.pas');
  TFile.WriteAllText(Path, Format(BAD_UNIT, [AMark]));
  TFile.WriteAllText(TPath.Combine(Dir, 'drag-lint-lint.json'), AConfig);
  var Linter: TLinter:= TLinter.Create(TDLPaths.Repo('rules'));
  try
    var Said: TJSONArray:= TLspCompletion.BuildDiagnostics(Linter, Path);
    try
      Result:= '';
      for var Item: TJSONValue in Said do
        if Item.GetValue<string>('code', '') = ARule then Result:= Result + Item.GetValue<string>('severity', '?');
    finally
      Said.Free;
    end;
  finally
    Linter.Free;
  end;
end;

{ How often `lint` reports the rule for the same file and settings. }
function TDLTV312EditorSyntaxTest.Reported(const AFolder: string): Integer;
begin
  var Dir: string:= TPath.Combine(FWork, AFolder);
  Result:= Length(TDLEngine.Run(['lint', TPath.Combine(Dir, 'uBad.pas'), '--config', TPath.Combine(Dir, 'drag-lint-lint.json'), '--library-db',
    'none', '--json', '--quiet'], Dir).StdOut.Split(['"' + RULE + '"'])) - 1;
end;

procedure TDLTV312EditorSyntaxTest.PublishedAsAnError;
begin
  Assert.AreEqual('1', Published('plain', '', '{}', RULE), 'the editor');
  Assert.AreEqual(1, Reported('plain'), 'lint');
end;

procedure TDLTV312EditorSyntaxTest.ADisabledRuleIsSilent;
begin
  Assert.AreEqual('', Published('off', '', '{"disabled": ["syntax-error"]}', RULE), 'the editor');
  Assert.AreEqual(0, Reported('off'), 'lint');
end;

procedure TDLTV312EditorSyntaxTest.TheSeverityOfTheSettingsCounts;
begin
  Assert.AreEqual('2', Published('mild', '', '{"severity": {"syntax-error": "warning"}}', RULE));
end;

procedure TDLTV312EditorSyntaxTest.AMarkedLineIsSilent;
begin
  Assert.AreEqual('', Published('marked', ' // dl:ok syntax-error -- the test wants it', '{}', RULE), 'the editor');
  Assert.AreEqual(0, Reported('marked'), 'lint');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312EditorSyntaxTest);

end.