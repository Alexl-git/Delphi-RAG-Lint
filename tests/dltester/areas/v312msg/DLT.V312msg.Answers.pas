unit DLT.V312msg.Answers;

/// <summary>What the engine answers to a request it cannot fulfil, or fulfils in a narrower way than asked (2.12).</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The fix redundant-cast and the file it is given; an option of another repo verb; a library index with a name of its own.</summary>
  [TestFixture]
  [Category('v312msg')]
  TDLTV312msgAnswersTest = class
  strict private
    FFx: TC4Fx;
    procedure MakeCasts;
  public
    /// <summary>An empty scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`lint &lt;file&gt; --fix --fix-rule redundant-cast` plans for that file only; without a file for the whole index.</summary>
    [Test] procedure CastFix_KeepsToTheFile;
    /// <summary>A folder is a scope too.</summary>
    [Test] procedure CastFix_TakesAFolder;
    /// <summary>A file that the index does not hold is named; before, its casts were just absent from the plan.</summary>
    [Test] procedure CastFix_SaysThatTheFileIsNotIndexed;
    /// <summary>gen-orm refuses --overwrite-edited in one line that names the verb which takes it, with and without a value.</summary>
    [TestCase('without a value', '')]
    [TestCase('with a value', 'all')]
    procedure GenOrm_NamesTheVerbThatTakesTheOption(const pValue: string);
    /// <summary>update-orm takes it, and says what is missing when the value is.</summary>
    [Test] procedure UpdateOrm_AsksForTheValue;
    /// <summary>MCP find_unit with a project index still asks the served library, whatever the file of the library is called.</summary>
    [Test] procedure McpFindUnit_KnowsALibraryByItsSection;
    /// <summary>exclude_units of rule_overrides names a program with or without the ending of its file.</summary>
    [TestCase('without the ending', 'App')]
    [TestCase('with the ending', 'App.dpr')]
    procedure ExcludeUnits_TakesAProgram(const pName: string);
  end;

implementation

uses
  DLT.Process,
  DLT.Paths,
  DRagLint.Lint.Config,
  Winapi.Windows,
  System.SysUtils;

const
  ENV_MANIFEST      = 'DRAGLINT_MANIFEST';
  EXIT_USAGE        = 2;
  EXIT_UNKNOWN_FLAG = 3;
  NL                = #13#10;

procedure TDLTV312msgAnswersTest.Setup;
begin
  FFx:= TC4Fx.Create('v312msgAnswers');
end;

procedure TDLTV312msgAnswersTest.TearDown;
begin
  FreeAndNil(FFx);
end;

{ A project of two units with one needless cast each. }
procedure TDLTV312msgAnswersTest.MakeCasts;
begin
  for var Name: string in ['uOne', 'sub\uTwo'] do
    FFx.Put(Name + '.pas', 'unit ' + Name.Replace('sub\', '') + ';' + NL + 'interface' + NL + 'type' + NL + '  TThing' + Name.Replace('sub\', '') + ' = class' + NL +
      '    procedure Work;' + NL + '  end;' + NL + 'procedure Go(P: TThing' + Name.Replace('sub\', '') + ');' + NL + 'implementation' + NL +
      'procedure TThing' + Name.Replace('sub\', '') + '.Work;' + NL + 'begin' + NL + 'end;' + NL +
      'procedure Go(P: TThing' + Name.Replace('sub\', '') + ');' + NL + 'begin' + NL + '  TThing' + Name.Replace('sub\', '') + '(P).Work;' + NL + 'end;' + NL + 'end.' + NL);
  FFx.Put('Casts.dpr', 'program Casts;' + NL + 'uses' + NL + '  uOne in ''uOne.pas'',' + NL + '  uTwo in ''sub\uTwo.pas'';' + NL + 'begin' + NL + 'end.' + NL);
  var Ix: TC4Res:= FFx.IndexProject(FFx.P('Casts.dpr'), FFx.P('Casts.sqlite'));
  Assert.AreEqual(0, Ix.Code, Ix.Out);
end;

procedure TDLTV312msgAnswersTest.CastFix_KeepsToTheFile;
begin
  MakeCasts;
  var All: TC4Res:= FFx.Run(['lint', '--fix', '--fix-rule', 'redundant-cast', '--db', FFx.P('Casts.sqlite'), '--library-db', 'none']);
  Assert.Contains(All.Out, '2 identity cast(s)', 'control, the whole index: ' + All.Out);
  var One: TC4Res:= FFx.Run(['lint', FFx.P('uOne.pas'), '--fix', '--fix-rule', 'redundant-cast', '--db', FFx.P('Casts.sqlite'), '--library-db', 'none']);
  Assert.Contains(One.Out, '1 identity cast(s)', One.Out);
  Assert.DoesNotContain(One.Out, 'uTwo', One.Out);
end;

procedure TDLTV312msgAnswersTest.CastFix_TakesAFolder;
begin
  MakeCasts;
  var R: TC4Res:= FFx.Run(['lint', FFx.P('sub'), '--fix', '--fix-rule', 'redundant-cast', '--db', FFx.P('Casts.sqlite'), '--library-db', 'none']);
  Assert.Contains(R.Out, '1 identity cast(s)', R.Out);
  Assert.Contains(R.Out, 'uTwo.pas', R.Out);
end;

procedure TDLTV312msgAnswersTest.CastFix_SaysThatTheFileIsNotIndexed;
begin
  MakeCasts;
  FFx.Put('uNew.pas', FFx.Text('uOne.pas').Replace('uOne', 'uNew'));
  var R: TC4Res:= FFx.Run(['lint', FFx.P('uNew.pas'), '--fix', '--fix-rule', 'redundant-cast', '--db', FFx.P('Casts.sqlite'), '--library-db', 'none']);
  Assert.AreEqual(EXIT_USAGE, R.Code, R.Out);
  Assert.Contains(R.Out, 'uNew.pas is not in the index', R.Out);
end;

procedure TDLTV312msgAnswersTest.GenOrm_NamesTheVerbThatTakesTheOption(const pValue: string);
begin
  var Args: TArray<string>:= ['repo', 'gen-orm', '--overwrite-edited'];
  if pValue <> '' then Args:= Args + [pValue];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(EXIT_UNKNOWN_FLAG, R.Code, R.Out);
  Assert.Contains(R.Out, 'repo gen-orm does not take it; repo update-orm does', R.Out);
  Assert.AreEqual<Integer>(1, Length(R.Out.Trim.Split([#10])), 'one line: ' + R.Out);
end;

procedure TDLTV312msgAnswersTest.UpdateOrm_AsksForTheValue;
begin
  var R: TC4Res:= FFx.Run(['repo', 'update-orm', '--repo', FFx.P('none.db'), '--overwrite-edited']);
  Assert.AreEqual(EXIT_UNKNOWN_FLAG, R.Code, R.Out);
  Assert.Contains(R.Out, '--overwrite-edited needs a value', R.Out);
end;

procedure TDLTV312msgAnswersTest.McpFindUnit_KnowsALibraryByItsSection;
begin
  MakeCasts;
  FFx.Put('lib\uShelf.pas', 'unit uShelf;' + NL + 'interface' + NL + 'type' + NL + '  TShelf = class' + NL + '  end;' + NL + 'implementation' + NL + 'end.' + NL);
  var Ix: TC4Res:= FFx.Run(['index', FFx.P('lib'), '--db', FFx.P('shelf.sqlite')]);
  Assert.AreEqual(0, Ix.Code, Ix.Out);
  FFx.Put('drag-lint.json', '{ "indexes": { "sections": [ { "name": "Shelf", "source": "registry-libraries", "platforms": ["Win64"], "db": "' +
    FFx.P('shelf.sqlite').Replace('\', '\\') + '" } ] } }');
  FFx.Put('ask.txt', '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}' + #10 +
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"find_unit","arguments":{"name":"TShelf","in":"' + FFx.P('uOne.pas').Replace('\', '\\') + '","db":"' + FFx.P('Casts.sqlite').Replace('\', '\\') + '"}}}' + #10);
  { the server takes the environment of this process }
  var Before: string:= GetEnvironmentVariable(ENV_MANIFEST);
  SetEnvironmentVariable(ENV_MANIFEST, PChar(FFx.P('drag-lint.json')));
  var R: TDLProcResult;
  try
    R:= TDLProcess.RunStdIn(TDLPaths.EngineExe, ['serve', '--db', FFx.P('Casts.sqlite'), '--db', FFx.P('shelf.sqlite')], FFx.P('ask.txt'), FFx.Work, 60000);
  finally
    SetEnvironmentVariable(ENV_MANIFEST, if Before = '' then nil else PChar(Before));
  end;
  Assert.Contains(R.StdOut, 'uShelf', R.Both);
end;

procedure TDLTV312msgAnswersTest.ExcludeUnits_TakesAProgram(const pName: string);
begin
  FFx.Put('drag-lint-lint.json', Format('{ "rule_overrides": { "todo-comment": { "exclude_units": ["%s", "My.Unit"] } } }', [pName]));
  var Config: TLintConfig:= TLintConfig.Load(FFx.P('drag-lint-lint.json'), '');
  Assert.IsTrue(Config.IsRuleExcludedInUnit('todo-comment', FFx.P('App.dpr')), 'the program');
  Assert.IsTrue(Config.IsRuleExcludedInUnit('todo-comment', FFx.P('My.Unit.pas')), 'a dotted unit name');
  Assert.IsFalse(Config.IsRuleExcludedInUnit('todo-comment', FFx.P('Other.dpr')), 'another program');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312msgAnswersTest);

end.
