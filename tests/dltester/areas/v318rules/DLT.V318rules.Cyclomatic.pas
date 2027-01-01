unit DLT.V318rules.Cyclomatic;

/// <summary>2.18 RULES318: a group of one-statement arms is one decision for the limit of cyclomatic-complexity.</summary>
/// <remarks>Each test writes one routine with ARM_COUNT arms, more than the limit of 30. Category v318rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Which arms are a group and which count in full.</summary>
  [TestFixture]
  [Category('v318rules')]
  TDLTV318CyclomaticTest = class
  strict private
    FWork: string;
    function Message(const pFirst, pArm, pLast: string): string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A case or an if / else if chain of one-statement arms is one decision: no finding.</summary>
    /// <param name="pFirst">The line before the arms.</param>
    /// <param name="pArm">One arm; # is its number.</param>
    /// <param name="pLast">The line behind the arms.</param>
    [Test]
    [TestCase('calls', 'case N of|#: Work(#);|end;', '|')]
    [TestCase('calls whose value is stored', 'case N of|#: S := UpperCase(''#'');|end;', '|')]
    [TestCase('jumps', 'case N of|#: raise Exception.Create(''#'');|end;', '|')]
    [TestCase('alone in begin end', 'case N of|#: begin Work(#); { why } end;|end;', '|')]
    [TestCase('empty arms', 'case N of|#: ;|end;', '|')]
    [TestCase('if chain', 'if N = 0 then Work(0)|else if N = #00 then Work(#)|;', '|')]
    [TestCase('if chain with begin end', 'if N = 0 then Work(0)|else if N = #00 then begin Work(#); end|else S := '''';', '|')]
    [TestCase('beside one arm with an if', 'case N of 0: if M = 1 then Work(1);|#: Work(#);|end;', '|')]
    procedure GroupIsOneDecision(const pFirst, pArm, pLast: string);
    /// <summary>Arms with more than one plain statement, and ifs one after the other, count in full: a finding whose text is the old one.</summary>
    /// <param name="pFirst">The line before the arms.</param>
    /// <param name="pArm">One arm; # is its number.</param>
    /// <param name="pLast">The line behind the arms.</param>
    /// <param name="pCount">The number in the message.</param>
    [Test]
    [TestCase('two statements', 'case N of|#: begin Work(#); Work(M); end;|end;|41', '|')]
    [TestCase('a loop', 'case N of|#: with Form do Hide;|end;|41', '|')]
    [TestCase('an if inside', 'case N of|#: if M = # then Work(#);|end;|81', '|')]
    [TestCase('an and inside', 'case N of|#: Ok := Ok and (M = #);|end;|81', '|')]
    [TestCase('an if expression inside', 'case N of|#: S := if M = # then ''a'' else ''b'';|end;|81', '|')]
    [TestCase('an anonymous method', 'case N of|#: Run(procedure begin Work(#); end);|end;|41', '|')]
    [TestCase('ifs one after the other', 'Work(0);|if N = # then Work(#);|Work(1);|41', '|')]
    procedure OtherArmsCountInFull(const pFirst, pArm, pLast, pCount: string);
    /// <summary>An `or` in the conditions of a chain still counts; the message then gives both numbers.</summary>
    [Test] procedure ConditionsStillCount;
    /// <summary>The index keeps the full number, so metrics, charts and the Complexity fact do not change.</summary>
    [Test] procedure StoredNumberIsTheFullOne;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON,
  DLT.Engine, DLT.WorkDir;

const
  AREA = 'v318rules';
  RULE = 'cyclomatic-complexity';
  ARM_COUNT = 40;
  UNIT_NAME = 'uArms.pas';

procedure TDLTV318CyclomaticTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLTV318CyclomaticTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The message of the only finding, '' when there is none. }
function TDLTV318CyclomaticTest.Message(const pFirst, pArm, pLast: string): string;
begin
  var Arms: TArray<string>;
  SetLength(Arms, ARM_COUNT);
  for var I: Integer:= 1 to ARM_COUNT do Arms[I - 1]:= '    ' + pArm.Replace('#', I.ToString);
  var Text: string:= 'unit uArms;'#13#10'interface'#13#10'implementation'#13#10'procedure P(N, M: Integer);'#13#10'begin'#13#10'  ' + pFirst + #13#10 +
    string.Join(#13#10, Arms) + #13#10'  ' + pLast + #13#10'end;'#13#10'end.'#13#10;
  var Path: string:= TPath.Combine(FWork, UNIT_NAME);
  TFile.WriteAllText(Path, Text, TEncoding.ASCII);
  var Json: string:= TDLEngine.Run(['lint', Path, '--library-db', 'none', '--rule', RULE, '--json'], FWork).StdOut;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    Assert.IsTrue(Doc is TJSONArray, Json);
    Result:= '';
    for var Finding: TJSONValue in TJSONArray(Doc) do
      if Finding.GetValue<string>('rule') = RULE then Result:= Result + Finding.GetValue<string>('message');
  finally
    Doc.Free;
  end;
end;

procedure TDLTV318CyclomaticTest.GroupIsOneDecision(const pFirst, pArm, pLast: string);
begin
  Assert.AreEqual('', Message(pFirst, pArm, pLast));
end;

// positive-control: the rule still reports everything that is no group
procedure TDLTV318CyclomaticTest.OtherArmsCountInFull(const pFirst, pArm, pLast, pCount: string);
begin
  Assert.AreEqual('Routine has cyclomatic complexity ' + pCount + ' (max 30) -- consider extracting sub-routines.', Message(pFirst, pArm, pLast));
end;

procedure TDLTV318CyclomaticTest.ConditionsStillCount;
begin
  { 1 + 41 links + 40 times or; the group leaves 1 + 1 + 40 }
  Assert.AreEqual('Routine has cyclomatic complexity 82 (max 30; 42 when each group of one-statement arms counts once) -- consider extracting sub-routines.',
    Message('if N = 0 then Work(0)', 'else if (N = #00) or (M = #) then Work(#)', ';'));
end;

procedure TDLTV318CyclomaticTest.StoredNumberIsTheFullOne;
begin
  Assert.AreEqual('', Message('case N of', '#: Work(#);', 'end;'));
  var Db: string:= TPath.Combine(FWork, 'a.sqlite');
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  var Rows: string:= TDLEngine.Run(['metrics', '--db', Db, '--level', 'routine', '--json'], FWork).StdOut;
  Assert.Contains(Rows.Replace(' ', ''), '"cyclomatic":41', Rows);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318CyclomaticTest);

end.
