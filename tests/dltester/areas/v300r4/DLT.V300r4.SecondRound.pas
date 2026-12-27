unit DLT.V300r4.SecondRound;

/// <summary>2.10 R4b: handlers that let an exception out of a thread, the number of applied fixes, --no-compile-gate where every
/// rewrite is built, an invented review hash, pictures without an index, and unknown members of the workspace file.</summary>
/// <remarks>Category v300r4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each test writes its files into a folder of its own.</summary>
  [TestFixture]
  [Category('v300r4')]
  TDLV300R4SecondTest = class
  strict private
    FWork: string;
    procedure Put(const pName, pText: string);
    function PathOf(const pName: string): string;
    function Reported(const pName, pRule: string): Integer;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>TThread.Execute with one try..except: reported when the exception still leaves it.</summary>
    /// <param name="pBody">The body of Execute.</param>
    /// <param name="pCount">Findings of exception-escapes-thread.</param>
    [Test]
    [TestCase('no handler', 'Work;|1', '|')]
    [TestCase('raise alone', 'try Work; except raise; end;|1', '|')]
    [TestCase('logged and raised', 'try Work; except on E: Exception do begin Log(E.Message); raise; end; end;|1', '|')]
    [TestCase('raised in the else part', 'try Work; except on E: EAbort do Log(E.Message); else raise; end;|1', '|')]
    [TestCase('one class only', 'try Work; except on E: EAbort do Log(E.Message); end;|1', '|')]
    [TestCase('one class only, in a loop', 'while not Terminated do try Work; except on E: EAbort do Log(E.Message); end;|1', '|')]
    [TestCase('raised to an outer handler', 'try try Work; except raise; end; except on E: Exception do Log(E.Message); end;|0', '|')]
    [TestCase('kept inside a handler of one class', 'try try Work; except on E: Exception do Log(E.Message); end; except on E: EAbort do Log(E.Message); end;|0', '|')]
    [TestCase('every exception', 'try Work; except on E: Exception do Log(E.Message); end;|0', '|')]
    [TestCase('every exception, no variable', 'try Work; except on SysUtils.Exception do Log(''x''); end;|0', '|')]
    [TestCase('one class and the rest', 'try Work; except on E: EAbort do raise; on E: Exception do Log(E.Message); end;|0', '|')]
    [TestCase('one class and else', 'try Work; except on E: EAbort do Log(E.Message); else Log(''x''); end;|0', '|')]
    [TestCase('raised under a condition', 'try Work; except Log(''x''); if Finished then raise; end;|0', '|')]
    [TestCase('nothing done', 'try Work; except end;|0', '|')]
    procedure Thread_WhatLeavesTheHandler(const pBody: string; pCount: Integer);
    /// <summary>Two findings in one expression: the pass writes one edit and says so; the next pass writes the other.</summary>
    [Test] procedure FixCount_NestedParentheses;
    /// <summary>The fixes that are always built refuse --no-compile-gate with 2 and write nothing.</summary>
    /// <param name="pRule">The rule named with --fix-rule.</param>
    [Test]
    [TestCase('with-statement', 'with-statement')]
    [TestCase('nested-with', 'nested-with')]
    [TestCase('redundant-cast', 'redundant-cast')]
    procedure NoCompileGate_Refused(const pRule: string);
    /// <summary>No last digit makes an invented hash a review of cognitive-complexity; the true hash is one.</summary>
    [Test] procedure Marker_InventedHash;
    /// <summary>default-encoding-io without an index: a picture property is no text, a list of lines is.</summary>
    /// <param name="pStatement">The call.</param>
    /// <param name="pCount">Findings.</param>
    [Test]
    [TestCase('Picture', 'Image1.Picture.LoadFromFile(P);|0', '|')]
    [TestCase('Glyph', 'Button1.Glyph.LoadFromFile(P);|0', '|')]
    [TestCase('Picture of the class itself', 'Picture.SaveToFile(P);|0', '|')]
    [TestCase('Lines', 'Memo1.Lines.LoadFromFile(P);|1', '|')]
    [TestCase('a string list with that name', 'Glyph.LoadFromFile(P);|1', '|')]
    procedure Encoding_PictureWithoutIndex(const pStatement: string; pCount: Integer);
    /// <summary>`workspace add` keeps the members it does not know, of the file and of a project.</summary>
    [Test] procedure Workspace_AddKeepsMembers;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.Lint.MarkerHash,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

// positive-control: exception-escapes-thread, default-encoding-io, redundant-parentheses
const
  AREA        = 'v300r4';
  RULE_THREAD = 'exception-escapes-thread';
  RULE_CODE   = 'default-encoding-io';
  RULE_COGNITIVE = 'cognitive-complexity';
  LAST_DIGIT  = 15;
  VALUE       = 40;
  WORKSPACE   = 'ws.json';
  THREAD_UNIT = 'unit Th;~interface~uses SysUtils, Classes;~type~  TWork = class(TThread)~  protected~    procedure Execute; override;~  end;~' +
    'implementation~procedure TWork.Execute;~begin~  %s~end;~end.~';
  NESTED_UNIT = 'unit Pa;~interface~function F(A, B: Integer): Integer;~implementation~function F(A, B: Integer): Integer;~begin~' +
    '  Result := (((A + B)));~end;~end.~';
  WITH_UNIT = 'unit Wi;~interface~implementation~procedure A(P: TObject);~begin~  with P do Free;~end;~end.~';
  PICTURE_UNIT = 'unit Pi;~interface~uses Classes;~procedure A(const P: string; Glyph: TStringList);~implementation~' +
    'procedure A(const P: string; Glyph: TStringList);~begin~  %s~end;~end.~';
  WORKSPACE_TEXT = '{"comment": "mine", "name": "w", "shared_db": "x.sqlite", "projects": [{"note": "keep", "path": "a.dproj", "scan_dir": true}], "later": {"k": 1}}';

procedure TDLV300R4SecondTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLV300R4SecondTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV300R4SecondTest.PathOf(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV300R4SecondTest.Put(const pName, pText: string);
begin
  TFile.WriteAllText(PathOf(pName), pText.Replace('~', #13#10), TEncoding.ASCII);
end;

function TDLV300R4SecondTest.Reported(const pName, pRule: string): Integer;
begin
  Result:= TDLJson.Findings(TDLEngine.Run(['lint', PathOf(pName), '--rule', pRule, '--json'], FWork).StdOut).CountOf(pRule);
end;

procedure TDLV300R4SecondTest.Thread_WhatLeavesTheHandler(const pBody: string; pCount: Integer);
begin
  Put('Th.pas', Format(THREAD_UNIT, [pBody]));
  Assert.AreEqual(pCount, Reported('Th.pas', RULE_THREAD));
end;

procedure TDLV300R4SecondTest.FixCount_NestedParentheses;
begin
  Put('Pa.pas', NESTED_UNIT);
  var Fix: TArray<string>:= ['lint', PathOf('Pa.pas'), '--fix', '--apply', '--no-backup'];
  var Run: TDLRunResult:= TDLEngine.Run(Fix, FWork);
  Assert.Contains(Run.StdOut, 'fix: 2 certain (1 applied, 1 left for the next --fix run)');
  Assert.Contains(Run.StdOut, 'applied 1 edit(s)');
  Run:= TDLEngine.Run(Fix, FWork);
  Assert.Contains(Run.StdOut, 'fix: 1 certain (applied)');
  Assert.Contains(TFile.ReadAllText(PathOf('Pa.pas')), ':= (A + B);');
end;

procedure TDLV300R4SecondTest.NoCompileGate_Refused(const pRule: string);
begin
  Put('Wi.pas', WITH_UNIT);
  Put('Wi.dpr', 'program Wi;~uses Wi in ''Wi.pas'';~begin~end.~');
  var Before: string:= TFile.ReadAllText(PathOf('Wi.pas'));
  TDLEngine.Run(['index', FWork, '--db', PathOf('w.sqlite')], FWork);
  var Run: TDLRunResult:= TDLEngine.Run(['lint', PathOf('Wi.pas'), '--fix', '--fix-rule', pRule, '--apply', '--no-compile-gate', '--db', PathOf('w.sqlite'),
    '--project', PathOf('Wi.dpr'), '--library-db', 'none'], FWork);
  Assert.AreEqual(2, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.Contains(Run.StdOut + Run.StdErr, 'cannot take --no-compile-gate');
  Assert.AreEqual(Before, TFile.ReadAllText(PathOf('Wi.pas')));
end;

procedure TDLV300R4SecondTest.Marker_InventedHash;
begin
  var Lines: TArray<string>:= ['unit Mk;', 'interface', 'implementation', 'procedure Work(A: Integer);', 'begin', '  if A > 1 then Halt;', 'end;', 'end.'];
  var Header: Integer:= 4;
  for var Digit: Integer:= 0 to LAST_DIGIT do
    Assert.IsTrue(MarkerVerdict(Lines, RULE_COGNITIVE, '000' + IntToHex(Digit, 1), Header, VALUE) = mvStale, 'digit ' + IntToHex(Digit, 1));
  Assert.IsTrue(MarkerVerdict(Lines, RULE_COGNITIVE, ExpectedHash(Lines, RULE_COGNITIVE, Header, VALUE), Header, VALUE) = mvVerified, 'the true hash');
end;

procedure TDLV300R4SecondTest.Encoding_PictureWithoutIndex(const pStatement: string; pCount: Integer);
begin
  Put('Pi.pas', Format(PICTURE_UNIT, [pStatement]));
  Assert.AreEqual(pCount, Reported('Pi.pas', RULE_CODE));
end;

procedure TDLV300R4SecondTest.Workspace_AddKeepsMembers;
begin
  Put(WORKSPACE, WORKSPACE_TEXT);
  Put('b.dproj', '<Project/>');
  Assert.AreEqual(0, TDLEngine.Run(['workspace', 'add', PathOf('b.dproj'), '--config', PathOf(WORKSPACE)], FWork).ExitCode);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(PathOf(WORKSPACE)));
  try
    Assert.AreEqual('mine', Root.GetValue<string>('comment', ''));
    Assert.AreEqual('1', Root.GetValue<string>('later.k', ''));
    Assert.AreEqual('x.sqlite', Root.GetValue<string>('shared_db', ''));
    Assert.AreEqual('keep', Root.GetValue<string>('projects[0].note', ''));
    Assert.IsTrue(Root.GetValue<Boolean>('projects[0].scan_dir', False));
    Assert.AreEqual(PathOf('b.dproj'), Root.GetValue<string>('projects[1].path', ''));
  finally
    Root.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300R4SecondTest);

end.
