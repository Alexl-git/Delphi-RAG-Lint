unit DLT.V312applyjson.Answers;

/// <summary>2.12 IDELOOK312: a change refused under --apply --json says so in the document on stdout and ends with a
/// non-zero exit code; a change that was written says that. Before, rename, safe-delete, extract-method and find-unit
/// printed the list of edits, wrote nothing and ended with 0.</summary>
/// <remarks>Category v312applyjson. No case builds: the written ones use --no-compile-gate or the ungated test seam.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v312applyjson')]
  TDLV312ApplyJsonTest = class
  strict private
    FW: TD4Fx;
    procedure ExpectRefused(const pArgs: string; pExit: Integer; const pCode, pReasonPart: string);
    procedure ExpectWritten(const pArgs, pFile: string);
    function SourceText: string;
  public
    /// <summary>Two units without a project file, indexed.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Removes the scratch folder.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>One verb, one refusal: exit code, "applied": false, code and reason, and not a byte written.</summary>
    /// <param name="pArgs">The command line without --db, --apply and --json; {pas}, {use}, {dir} are the fixture's.</param>
    /// <param name="pExit">The exit code.</param>
    /// <param name="pCode">refused.code.</param>
    /// <param name="pReasonPart">A part of refused.reason.</param>
    [Test]
    [TestCase('rename', 'rename --kind symbol --name uOne.TOne.Used --to Taken|2|no-library|library', '|')]
    [TestCase('rename-qname', 'rename --qname uOne.TOne.Used --to Taken|2|no-library|library', '|')]
    [TestCase('rename-reserved', 'rename --kind symbol --name uOne.TOne.Used --to begin|2|refused|reserved', '|')]
    [TestCase('rename-absent', 'rename --kind symbol --name uOne.TOne.Nowhere --to Taken|1|refused|No edits', '|')]
    [TestCase('safe-delete-used', 'safe-delete --name uOne.TOne.Used|2|refused|reference', '|')]
    [TestCase('safe-delete-no-project', 'safe-delete --name uOne.TOne.Unused|2|no-project|no project builds', '|')]
    [TestCase('extract-method-range', 'extract-method --in {pas} --from-line 1 --to-line 2 --name Part|2|refused|', '|')]
    [TestCase('extract-method-no-project', 'extract-method --in {pas} --from-line 24 --to-line 24 --name Part|2|no-project|no project builds', '|')]
    [TestCase('find-unit-no-project', 'find-unit --name TLone --in {use}|2|no-project|no project builds', '|')]
    [TestCase('change-signature', 'change-signature --name uOne.TOne.Used --add "pMore: Integer=0"|2|no-project|no project builds', '|')]
    [TestCase('create-enum-helper', 'create-enum-helper --qname TKind|2|no-project|no project builds', '|')]
    [TestCase('lazy-init', 'lazy-init --unit uNowhere|2|refused|uNowhere', '|')]
    [TestCase('allow', 'allow --in {dir}\none.pas --line 1 --rule with-statement --reason x|2|refused|', '|')]
    procedure RefusedChangeSaysSo(const pArgs: string; pExit: Integer; const pCode, pReasonPart: string);
    /// <summary>rename with a project and no --library-db: the proof needs the library, so nothing is written.</summary>
    [Test]
    procedure RenameWithoutALibraryIsRefused;
    /// <summary>create-enum-helper keeps its own document when the enum has a helper; it names the reason too.</summary>
    [Test]
    procedure ExistingEnumHelperNamesTheReason;
    /// <summary>The verbs write under --apply --json, answer "applied": true with the file, and end with 0.</summary>
    /// <param name="pArgs">As above.</param>
    /// <param name="pFile">The file that is written.</param>
    [Test]
    [TestCase('safe-delete', 'safe-delete --name uOne.TOne.Unused --no-compile-gate|uOne.pas', '|')]
    [TestCase('extract-method', 'extract-method --in {pas} --from-line 24 --to-line 24 --name Part --no-compile-gate|uOne.pas', '|')]
    [TestCase('find-unit', 'find-unit --name TLone --in {use} --no-compile-gate|uTwo.pas', '|')]
    [TestCase('rename-param', 'rename --kind param --in {pas} --line 22 --col 21 --to pOther|uOne.pas', '|')]
    procedure WrittenChangeSaysSo(const pArgs, pFile: string);
    /// <summary>Without --apply the answer is the array of edits, as before, exit 0, nothing written.</summary>
    /// <param name="pArgs">As above.</param>
    [Test]
    [TestCase('rename', 'rename --kind symbol --name uOne.TOne.Used --to Taken')]
    [TestCase('rename-qname', 'rename --qname uOne.TOne.Used --to Taken')]
    [TestCase('safe-delete', 'safe-delete --name uOne.TOne.Unused')]
    [TestCase('find-unit', 'find-unit --name TLone --in {use}')]
    procedure WithoutApplyTheEditsAreListed(const pArgs: string);
    /// <summary>Without --apply a refusal still leaves stdout empty (the 2.8 rule).</summary>
    [Test]
    procedure WithoutApplyARefusalLeavesStdoutEmpty;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Engine,
  DLT.WorkDir;

const
  SCHEMA_APPLY = 'drag-lint/apply-result/1';
  EXIT_REFUSED = 2;
  SEAM_UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';

function WordsOf(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Word:= '';
  var Quoted:= False;
  for var C: Char in pLine + ' ' do
    if C = '"' then Quoted:= not Quoted
    else if (C <> ' ') or Quoted then Word:= Word + C
    else if Word <> '' then
    begin
      Result:= Result + [Word];
      Word:= '';
    end;
end;

function ArgsOf(const pFx: TD4Fx; const pLine: string; const pMore: array of string): TArray<string>;
begin
  Result:= nil;
  for var Word: string in WordsOf(pLine) do
    Result:= Result + [Word.Replace('{pas}', TPath.Combine(pFx.Dir, 'uOne.pas')).Replace('{use}', TPath.Combine(pFx.Dir, 'uTwo.pas'))
      .Replace('{dir}', pFx.Dir)];
  if not pLine.StartsWith('allow') then Result:= Result + ['--db', pFx.Db];
  for var More: string in pMore do Result:= Result + [More];
end;

function DocumentOf(const pRun: TDLRunResult): TJSONObject;
begin
  var Doc:= TJSONObject.ParseJSONValue(pRun.StdOut.Trim, False, False);
  if Doc is TJSONObject then Exit(TJSONObject(Doc));
  Doc.Free;
  Result:= nil;
  Assert.Fail(Format('stdout is not one JSON object (exit %d): [%s] stderr: [%s]', [pRun.ExitCode, pRun.StdOut, pRun.StdErr]));
end;

procedure TDLV312ApplyJsonTest.Setup;
begin
  FW:= TD4.NewFx('applyjson');
  TD4.Put(FW, 'uLone.pas', ['unit uLone;', 'interface', 'type', '  TLone = class', '  end;', 'implementation', 'end.']);
  TD4.Put(FW, 'uTwo.pas', ['unit uTwo;', 'interface', 'type', '  TTwo = class', '    procedure Go;', '  end;', 'implementation',
    'procedure TTwo.Go;', 'begin', '  TLone.Create.Free;', 'end;', 'end.']);
  TD4.Put(FW, 'uOne.pas', [
    'unit uOne;',                                    // 1
    'interface',
    'type',
    '  TKind = (kOne, kTwo);',
    '  TOne = class',                                // 5
    '  private',
    '    procedure Unused;',
    '  public',
    '    procedure Used(pCount: Integer);',
    '    procedure Go;',                             // 10
    '  end;',
    'implementation',
    'procedure TOne.Unused;',
    'begin',
    'end;',                                          // 15
    'procedure TOne.Go;',
    'begin',
    '  Used(1);',
    'end;',
    '',                                              // 20
    '',
    'procedure TOne.Used(pCount: Integer);',
    'begin',
    '  Writeln(pCount);',
    'end;',                                          // 25
    'end.']);
  TDLEngine.Run(['index', FW.Dir, '--db', FW.Db], FW.Dir);
end;

procedure TDLV312ApplyJsonTest.TearDown;
begin
  TDLWorkDir.Drop(FW.Work);
end;

function TDLV312ApplyJsonTest.SourceText: string;
begin
  Result:= '';
  for var Name: string in ['uOne.pas', 'uTwo.pas', 'uLone.pas'] do
    Result:= Result + TFile.ReadAllText(TPath.Combine(FW.Dir, Name));
end;

procedure TDLV312ApplyJsonTest.ExpectRefused(const pArgs: string; pExit: Integer; const pCode, pReasonPart: string);
begin
  var Before:= SourceText;
  var Run:= TDLEngine.Run(ArgsOf(FW, pArgs, ['--apply', '--json']), FW.Dir);
  var Doc:= DocumentOf(Run);
  try
    Assert.AreEqual(SCHEMA_APPLY, Doc.GetValue<string>('schema', ''), Run.StdOut);
    Assert.IsFalse(Doc.GetValue<Boolean>('applied', True), Run.StdOut);
    Assert.AreEqual(pCode, Doc.GetValue<string>('refused.code', ''), Run.StdOut);
    var Reason:= Doc.GetValue<string>('refused.reason', '');
    Assert.IsTrue((Reason <> '') and ((pReasonPart = '') or Reason.ToLower.Contains(pReasonPart.ToLower)), Run.StdOut);
    Assert.AreEqual(pExit, Doc.GetValue<Integer>('exit_code', 0), Run.StdOut);
  finally
    Doc.Free;
  end;
  Assert.AreEqual(pExit, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.AreEqual(Before, SourceText, 'a refused change wrote a file');
end;

procedure TDLV312ApplyJsonTest.RefusedChangeSaysSo(const pArgs: string; pExit: Integer; const pCode, pReasonPart: string);
begin
  ExpectRefused(pArgs, pExit, pCode, pReasonPart);
end;

procedure TDLV312ApplyJsonTest.RenameWithoutALibraryIsRefused;
begin
  { the ancestor is a library class: only the library can tell that it has no member of the new name }
  TD4.Put(FW, 'uLone.pas', ['unit uLone;', 'interface', 'uses System.Classes;', 'type', '  TLone = class(TComponent)', '  public', '    procedure Mine;',
    '  end;', 'implementation', 'procedure TLone.Mine;', 'begin', 'end;', 'end.']);
  TDLEngine.Run(['index', FW.Dir, '--db', FW.Db], FW.Dir);
  ExpectRefused('rename --kind symbol --name uLone.TLone.Mine --to Yours --project {dir}\P.dproj', EXIT_REFUSED, 'no-library', 'library');
end;

procedure TDLV312ApplyJsonTest.ExistingEnumHelperNamesTheReason;
begin
  TDLEngine.Run(ArgsOf(FW, 'create-enum-helper --qname TKind --apply --no-compile-gate', []), FW.Dir);
  TDLEngine.Run(['index', FW.Dir, '--db', FW.Db], FW.Dir);
  var Run:= TDLEngine.Run(ArgsOf(FW, 'create-enum-helper --qname TKind --no-compile-gate', ['--apply', '--json']), FW.Dir);
  var Doc:= DocumentOf(Run);
  try
    Assert.AreEqual('exists', Doc.GetValue<string>('action', ''), Run.StdOut);
    Assert.IsFalse(Doc.GetValue<Boolean>('applied', True), Run.StdOut);
    Assert.AreEqual('exists', Doc.GetValue<string>('refused.code', ''), Run.StdOut);
    Assert.IsTrue(Doc.GetValue<string>('refused.reason', '') <> '', Run.StdOut);
  finally
    Doc.Free;
  end;
  Assert.AreEqual(1, Run.ExitCode, Run.StdOut);
end;

procedure TDLV312ApplyJsonTest.ExpectWritten(const pArgs, pFile: string);
begin
  var Target:= TPath.Combine(FW.Dir, pFile);
  var Before:= TFile.ReadAllText(Target);
  var Run:= TDLEngine.Run(ArgsOf(FW, pArgs, ['--apply', '--json']), FW.Dir);
  var Doc:= DocumentOf(Run);
  try
    Assert.AreEqual(SCHEMA_APPLY, Doc.GetValue<string>('schema', ''), Run.StdOut);
    Assert.IsTrue(Doc.GetValue<Boolean>('applied', False), Run.StdOut);
    Assert.IsTrue(Doc.GetValue<Integer>('edits', 0) > 0, Run.StdOut);
    Assert.IsTrue(SameText(pFile, TPath.GetFileName(Doc.GetValue<string>('files[0]', ''))), Run.StdOut);
  finally
    Doc.Free;
  end;
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.AreNotEqual(Before, TFile.ReadAllText(Target), 'the file was not written');
end;

procedure TDLV312ApplyJsonTest.WrittenChangeSaysSo(const pArgs, pFile: string);
begin
  SetEnvironmentVariable(PChar(SEAM_UNGATED), '1');
  try
    ExpectWritten(pArgs, pFile);
  finally
    SetEnvironmentVariable(PChar(SEAM_UNGATED), nil);
  end;
end;

procedure TDLV312ApplyJsonTest.WithoutApplyTheEditsAreListed(const pArgs: string);
begin
  var Before:= SourceText;
  var Run:= TDLEngine.Run(ArgsOf(FW, pArgs, ['--json']), FW.Dir);
  var Doc:= TJSONObject.ParseJSONValue(Run.StdOut.Trim, False, False);
  try
    Assert.IsTrue((Doc is TJSONArray) and (TJSONArray(Doc).Count > 0), Run.StdOut + Run.StdErr);
  finally
    Doc.Free;
  end;
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.AreEqual(Before, SourceText);
end;

procedure TDLV312ApplyJsonTest.WithoutApplyARefusalLeavesStdoutEmpty;
begin
  var Run:= TDLEngine.Run(ArgsOf(FW, 'safe-delete --name uOne.TOne.Used', ['--json']), FW.Dir);
  Assert.AreEqual(EXIT_REFUSED, Run.ExitCode);
  Assert.AreEqual('', Run.StdOut.Trim);
  Assert.IsTrue(Run.StdErr.Contains('REFUSED'), Run.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV312ApplyJsonTest);

end.
