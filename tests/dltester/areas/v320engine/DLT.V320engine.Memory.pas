unit DLT.V320engine.Memory;

/// <summary>A rule that runs out of memory costs that rule, not the report: the other findings are there, the rule is named, the exit code is 3.</summary>
/// <remarks>Category v320engine. DRAGLINT_TEST_FAULT plants the lack of memory.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>lint and lint-all with a rule that has no memory.</summary>
  [TestFixture]
  [Category('v320engine')]
  TDLTV320RuleMemoryTest = class
  strict private
    FFx: TC4Fx;
    FDb: string;
    function Json(const pFault: string; const pArgs: array of string; out pExit: Integer; out pErr: string): string;
  public
    /// <summary>A project of a unit with findings of several rules.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Only the findings of that rule are missing.</summary>
    /// <param name="pVerb">The command and its flags, with blanks.</param>
    /// <param name="pClass">The exception: of the program, or of SQLite.</param>
    [Test]
    [TestCase('lint', 'lint,EOutOfMemory')]
    [TestCase('lint sqlite', 'lint,SQLITE_NOMEM')]
    [TestCase('lint-all', 'lint-all,EOutOfMemory')]
    [TestCase('lint-all two processes', 'lint-all --jobs 2,EOutOfMemory')]
    procedure OnlyThatRuleIsLost(const pVerb, pClass: string);
    /// <summary>The text report names the rule in its count line.</summary>
    [Test] procedure TextReport_NamesTheRule;
  end;

implementation

uses
  System.Classes,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  FAULT_ENV = 'DRAGLINT_TEST_FAULT';
  VICTIM    = 'unused-local';
  NOTICE    = 'rule-skipped-error';
  RUN_MS    = 180000;
  EXIT_NO_MEMORY = 3;
  LINES: array[0..18] of string = ('unit uNoMem;', '', 'interface', '', 'procedure Go;', '', 'implementation', '', 'uses', '  System.SysUtils;', '',
    'procedure Go;', 'var', '  Unused: Integer;', 'begin', '  try', '    Beep;', '  except', '  end;');
  LAST_LINES = #13#10'end;'#13#10#13#10'end.'#13#10;

procedure TDLTV320RuleMemoryTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v320memory');
  FDb:= FFx.P('mem.sqlite');
  FFx.Put('src\drag-lint-lint.json', '{ "enabled": ["empty-except"] }'); { off by default }
  FFx.Put('src\uNoMem.pas', string.Join(#13#10, LINES) + LAST_LINES);
  FFx.Put('src\uOther.pas', (string.Join(#13#10, LINES) + LAST_LINES).Replace('uNoMem', 'uOther'));
  FFx.Run(['index', FFx.P('src'), '--db', FDb, '--library-db', 'none']);
end;

procedure TDLTV320RuleMemoryTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ rule|file|line of every finding, sorted; a notice only by its rule and message. }
function TDLTV320RuleMemoryTest.Json(const pFault: string; const pArgs: array of string; out pExit: Integer; out pErr: string): string;
begin
  SetEnvironmentVariable(FAULT_ENV, if pFault = '' then nil else PChar(pFault));
  var Ran: TDLProcResult;
  try
    Ran:= TDLProcess.Run(TT3.Exe, pArgs, FFx.Work, RUN_MS, {pMayEnd=}True);
  finally
    SetEnvironmentVariable(FAULT_ENV, nil);
  end;
  pExit:= Ran.ExitCode;
  pErr := Ran.StdErr;
  var Rows: TJSONValue:= TJSONObject.ParseJSONValue(Ran.StdOut);
  var List: TStringList:= TStringList.Create;
  try
    Assert.IsTrue(Rows is TJSONArray, 'a findings array: ' + Ran.StdOut + Ran.StdErr);
    for var Row: TJSONValue in TJSONArray(Rows) do
      List.Add(Row.GetValue<string>('rule', '') + '|' + Row.GetValue<string>('file_path', '') + '|' + Row.GetValue<string>('start_line', '') +
        (if Row.GetValue<string>('rule', '') = NOTICE then '|' + Row.GetValue<string>('message', '') else ''));
    List.Sort;
    Result:= List.Text;
  finally
    List.Free;
    Rows.Free;
  end;
end;

{ The lines of pText that do not begin with pRule. }
function Without(const pText, pRule: string): string;
begin
  Result:= '';
  for var Line: string in pText.Split([#13#10], TStringSplitOptions.ExcludeEmpty) do
    if not Line.StartsWith(pRule + '|') then Result:= Result + Line + #13#10;
end;

procedure TDLTV320RuleMemoryTest.OnlyThatRuleIsLost(const pVerb, pClass: string);
begin
  var Args: TArray<string>:= pVerb.Split([' ']);
  if pVerb = 'lint' then Args:= Args + [FFx.P('src\uNoMem.pas')];
  Args:= Args + ['--db', FDb, '--library-db', 'none', '--json'];
  var Code: Integer;
  var Err : string;
  var Sound: string:= Json('', Args, Code, Err);
  Assert.Contains(Sound, VICTIM + '|', 'control: the rule reports');
  Assert.AreEqual(1, Code, 'control: findings');
  var Left: string:= Json(VICTIM + '/' + pClass, Args, Code, Err);
  Assert.AreEqual(Without(Sound, VICTIM), Without(Left, NOTICE), 'the other findings');
  Assert.Contains(Left, 'rule ' + VICTIM + ': skipped for uNoMem.pas (', 'the report names the rule');
  Assert.Contains(Err, 'rule ' + VICTIM + ': skipped for uNoMem.pas (', 'stderr names the rule');
  Assert.AreEqual(EXIT_NO_MEMORY, Code, Err);
end;

procedure TDLTV320RuleMemoryTest.TextReport_NamesTheRule;
begin
  SetEnvironmentVariable(FAULT_ENV, VICTIM + '/EOutOfMemory');
  try
    var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', FFx.P('src\uNoMem.pas'), '--db', FDb, '--library-db', 'none'], FFx.Work, RUN_MS, {pMayEnd=}True);
    Assert.Contains(Ran.StdOut, 'empty-except', 'the other findings');
    Assert.Contains(Ran.StdOut, 'incomplete: 1 rule(s) failed on 1 file(s): ' + VICTIM + ' (uNoMem.pas)');
    Assert.AreEqual(EXIT_NO_MEMORY, Ran.ExitCode, Ran.StdErr);
  finally
    SetEnvironmentVariable(FAULT_ENV, nil);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV320RuleMemoryTest);

end.
