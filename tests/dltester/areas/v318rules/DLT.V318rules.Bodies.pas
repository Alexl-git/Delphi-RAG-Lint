unit DLT.V318rules.Bodies;

/// <summary>2.18 RULES318: missing-begin-end asks for begin-end only round a body that is complex enough, and repairs every body it reports.</summary>
/// <remarks>Category v318rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The value complex of the setting bodies, the default.</summary>
  [TestFixture]
  [Category('v318rules')]
  TDLTV318ComplexBodiesTest = class
  strict private
    FWork: string;
    procedure WriteUnit(const pText: string);
    function Lines(const pVerb, pSettings: string): string;
  public
    /// <summary>Writes the unit and its index into a work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A body of four lines and more with two control words and more is reported, in lint and in lint-all; a longer call, a loop with a
    /// simple body, an if expression, comments and empty lines are no reason.</summary>
    /// <param name="pVerb">The command.</param>
    /// <param name="pSettings">The settings of the project.</param>
    [Test]
    [TestCase('lint', 'lint|{}', '|')]
    [TestCase('lint-all', 'lint-all|{}', '|')]
    [TestCase('lint by name', 'lint|{"params":{"missing-begin-end":{"bodies":"complex"}}}', '|')]
    procedure ComplexBodies(const pVerb, pSettings: string);
    /// <summary>The threshold moves the limit: with 2 only the body with three control words is left.</summary>
    [Test] procedure ThresholdMovesTheLimit;
    /// <summary>The message names the lines, the control words and the limit.</summary>
    [Test] procedure MessageNamesTheNumbers;
    /// <summary>The repair puts begin and end round each reported body and no other, keeps the comments, passes the compiler and leaves
    /// nothing to report.</summary>
    [Test] procedure RepairCompiles;
    /// <summary>A conditional directive that starts inside the body and ends outside stops the repair.</summary>
    [Test] procedure RepairLeavesDirectivesAlone;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v318rules';
  RULE = 'missing-begin-end';
  CONFIG = 'drag-lint-lint.json';
  UNIT_FILE = 'uShapes.pas';
  HIT = '  // HIT';
  { two control words on four lines and more }
  MORE = '  // MORE';
  HEAD = 'unit uShapes;'#13#10'interface'#13#10'procedure Run(A, B: Integer);'#13#10'implementation'#13#10 +
    'procedure Two(A, B: Integer);'#13#10'begin'#13#10'end;'#13#10'procedure Run(A, B: Integer);'#13#10'begin'#13#10;
  TAIL = 'end;'#13#10'end.'#13#10;
  BODY: array[0..55] of string = (
    '  if A = 1 then',
    '    Two(A,',
    '      B,',
    '    );',
    '  if A = 2 then',
    '    for var I: Integer := 1 to 9 do',
    '    begin',
    '      Two(I, 1);',
    '    end;',
    '  if A = 3 then',
    '    if B = 1 then Two(A, B)',
    '    else Two(B, A);',
    '  if A = 4 then',
    '    Two(if A > B then A else B,',
    '      if A < B then A else B',
    '      +',
    '      1);',
    '  if A = 5 then',
    '    if B = 1 then',
    '      { a comment }',
    '',
    '      Two(A, B)',
    '    else Two(B, A);',
    '  if A = 6 then  // why',
    '    { the larger one }',
    '    if A > B then  // MORE',
    '      Two(A, B)',
    '    else',
    '      Two(B, A)  // last',
    '  else Two(A, A);',
    '  for var K: Integer := 1 to 9 do',
    '    if A > K then  // HIT',
    '      for var M: Integer := 1 to 2 do',
    '        while B < M do',
    '          Two(K, M);',
    '  if A = 7 then while B < 9 do',
    '    if B > A then',
    '      Two(A, B)',
    '    else Two(B, A);',
    '  if (A = 8) and',
    '    (B = 8) then',
    '    if A > 1 then  // MORE',
    '      Two(A, B)',
    '    else',
    '      Two(B, A);',
    '  if A = 9 then',
    '    try  // HIT',
    '      if B = 1 then',
    '        for var N: Integer := 1 to 2 do Two(N, B);',
    '    finally',
    '      Two(B, A);',
    '    end;',
    '  if A = 10 then',
    '  begin',
    '    Two(B, A);',
    '  end;');
  { the line of a body that starts on the line of its head carries its mark here }
  INLINE_BODY = '  if A = 7 then while B < 9 do';

{ The lines between HEAD and TAIL without the call that no compiler accepts. }
function Statements: string;
begin
  Result:= string.Join(#13#10, BODY).Replace('      B,'#13#10'    );', '      B'#13#10'    );') + #13#10;
end;

{ The numbers of the lines that are reported. }
function Marked(pMore: Boolean): string;
begin
  var Found: TArray<string>:= nil;
  var All: TArray<string>:= (HEAD + Statements).Split([#13#10]);
  for var I: Integer:= 0 to High(All) do
    if All[I].EndsWith(HIT) or (All[I] = INLINE_BODY) or pMore and All[I].EndsWith(MORE) then Found:= Found + [(I + 1).ToString];
  Result:= string.Join(' ', Found);
end;

procedure TDLTV318ComplexBodiesTest.WriteUnit(const pText: string);
begin
  TFile.WriteAllText(TPath.Combine(FWork, UNIT_FILE), pText, TEncoding.ASCII);
end;

procedure TDLTV318ComplexBodiesTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  WriteUnit(HEAD + Statements + TAIL);
  TDLEngine.Run(['index', FWork, '--db', TPath.Combine(FWork, 'b.sqlite'), '--library-db', 'none'], FWork);
end;

procedure TDLTV318ComplexBodiesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The reported lines, `12 15`. }
function TDLTV318ComplexBodiesTest.Lines(const pVerb, pSettings: string): string;
begin
  TFile.WriteAllText(TPath.Combine(FWork, CONFIG), pSettings, TEncoding.ASCII);
  var Args: TArray<string>:= [pVerb, '--db', TPath.Combine(FWork, 'b.sqlite'), '--library-db', 'none', '--rule', RULE, '--json'];
  if pVerb = 'lint' then Insert(TPath.Combine(FWork, UNIT_FILE), Args, 1);
  var Json: string:= TDLEngine.Run(Args, FWork).StdOut;
  var Found: TArray<string>:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    Assert.IsTrue(Doc is TJSONArray, Json);
    for var Finding: TJSONValue in TJSONArray(Doc) do Found:= Found + [Finding.GetValue<string>('start_line')];
  finally
    Doc.Free;
  end;
  Result:= string.Join(' ', Found);
end;

// positive-control: the marked bodies are reported
procedure TDLTV318ComplexBodiesTest.ComplexBodies(const pVerb, pSettings: string);
begin
  Assert.AreEqual(Marked({pMore=}True), Lines(pVerb, pSettings));
end;

procedure TDLTV318ComplexBodiesTest.ThresholdMovesTheLimit;
begin
  Assert.AreEqual(Marked({pMore=}False), Lines('lint', '{"thresholds":{"missing-begin-end":2}}'));
  Assert.Contains(TDLEngine.Run(['rules', '--json', '--rule', RULE], FWork).StdOut, '{"name":"threshold","type":"int","default":"1"}');
end;

procedure TDLTV318ComplexBodiesTest.MessageNamesTheNumbers;
begin
  var Text: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, UNIT_FILE), '--rule', RULE], FWork).StdOut;
  Assert.Contains(Text, 'This body without begin..end has 4 lines and 2 control words (max 1)');
end;

procedure TDLTV318ComplexBodiesTest.RepairCompiles;
begin
  TFile.WriteAllText(TPath.Combine(FWork, CONFIG), '{}', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'Shapes.dpr'), 'program Shapes;'#13#10'uses'#13#10'  uShapes in ''uShapes.pas'';'#13#10'begin'#13#10'  Run(1, 2);'#13#10 +
    'end.'#13#10, TEncoding.ASCII);
  var Project: string:= TPath.Combine(FWork, 'Shapes.dproj');
  TFile.WriteAllText(Project, TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\v166\autofix\AfDemo.dproj')).Replace('AfUnit', 'uShapes').Replace('AfDemo', 'Shapes'));
  var Path: string:= TPath.Combine(FWork, UNIT_FILE);
  var Run: TDLRunResult:= TDLEngine.Run(['lint', Path, '--db', TPath.Combine(FWork, 'b.sqlite'), '--library-db', 'none', '--project', Project, '--no-reindex',
    '--rule', RULE, '--fix', '--apply'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'proof: build 2 compiled every rewritten source file', 'the compile gate ran');
  var Text: string:= TFile.ReadAllText(Path);
  Assert.Contains(Text, '  if A = 6 then  // why'#13#10'  begin'#13#10'    { the larger one }'#13#10'    if A > B then  // MORE'#13#10'      Two(A, B)'#13#10 +
    '    else'#13#10'      Two(B, A)  // last'#13#10'  end'#13#10'  else Two(A, A);'#13#10);
  Assert.Contains(Text, '  if A = 7 then'#13#10'  begin'#13#10'    while B < 9 do'#13#10'    if B > A then'#13#10'      Two(A, B)'#13#10'    else Two(B, A);'#13#10'  end;'#13#10);
  Assert.Contains(Text, '    (B = 8) then'#13#10'  begin'#13#10'    if A > 1 then');
  Assert.Contains(Text, '      B'#13#10'    );'#13#10'  if A = 2 then'#13#10'    for', 'a body that is not reported stays');
  Assert.AreEqual('', Lines('lint', '{}'), Text);
end;

procedure TDLTV318ComplexBodiesTest.RepairLeavesDirectivesAlone;
const
  TEXT = HEAD + '  if A = 1 then'#13#10'    if A > B then'#13#10'      Two(A, B)'#13#10'    else'#13#10'    {$IFDEF X}'#13#10'      Two(B, A);'#13#10 +
    '    {$ELSE}'#13#10'      Two(B, B);'#13#10'    {$ENDIF}'#13#10 + TAIL;
begin
  WriteUnit(TEXT);
  Assert.AreNotEqual('', Lines('lint', '{}'), 'the body is reported');
  TDLEngine.Run(['lint', TPath.Combine(FWork, UNIT_FILE), '--rule', RULE, '--fix', '--apply', '--no-compile-gate'], FWork);
  Assert.AreEqual(TEXT, TFile.ReadAllText(TPath.Combine(FWork, UNIT_FILE)));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318ComplexBodiesTest);

end.
