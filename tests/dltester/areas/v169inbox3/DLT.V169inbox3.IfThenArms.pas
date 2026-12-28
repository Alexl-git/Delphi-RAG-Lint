unit DLT.V169inbox3.IfThenArms;

/// <summary>1.69 INBOX3 item 1 (docs\INBOX-ifthen-if-expression-tarray-create.md): ifthen-to-if-expression no longer
/// proposes an if-expression dcc64 cannot compile.</summary>
/// <remarks>
/// <para>Fixture tests\lint\v169inbox3\ifthen-dcc-arms.pas: a line marked {FIRE} must produce exactly one finding of
/// the rule, every other line none. Silent lines: arms holding TArray&lt;T&gt;.Create(..) or a bracket constructor [..]
/// (bare, array concat, argument to a TArray&lt;T&gt; parameter) -- each one E2010 under dcc64 37.0 (probed 2026-12-13).
/// Firing lines (positive controls): scalar literals, record-returning calls (dcc accepts them), indexing L[0], a
/// string call.</para>
/// <para>The rule runs by --rules-dir pointing at THIS tree's rules\. Category v169inbox3.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>ifthen-to-if-expression arms dcc64 rejects.</summary>
  [TestFixture]
  [Category('v169inbox3')]
  TDLTV169Inbox3IfThenArmsTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rule reports exactly the {FIRE} lines of the fixture.</summary>
    [Test] procedure FiresOnlyOnMarkedLines;
    /// <summary>Control: the fixture has firing lines and silent lines, so the test above cannot pass vacuously.</summary>
    [Test] procedure FixtureHasBothShapes;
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
  RULE_ID = 'ifthen-to-if-expression';
  FIXTURE = 'tests\lint\v169inbox3\ifthen-dcc-arms.pas';
  FIRE_MARK = '{FIRE}';
  IF_MARK = 'if C then';

/// <summary>Comma-joined 1-based numbers of the fixture lines that hold pMark.</summary>
function MarkedLines(const pMark: string): string;
begin
  Result:= '';
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(pMark) then
      Result:= Result + IntToStr(I + 1) + ',';
end;

procedure TDLTV169Inbox3IfThenArmsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169inbox3ifthen');
end;

procedure TDLTV169Inbox3IfThenArmsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: ifthen-to-if-expression
procedure TDLTV169Inbox3IfThenArmsTest.FiresOnlyOnMarkedLines;
begin
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    var Out: string:= TDLEngine.Run(['lint', '--json', '--enable', RULE_ID, '--rules-dir', TDLPaths.Repo('rules'), TDLPaths.Repo(FIXTURE)],
      FWork).StdOut;
    var Doc: TJSONArray:= TJSONObject.ParseJSONValue(Out.Substring(Out.IndexOf('['))) as TJSONArray;
    Assert.IsNotNull(Doc, 'lint --json parsed');
    try
      for var F: TJSONValue in Doc do
        if (F as TJSONObject).GetValue<string>('rule') = RULE_ID then
          Lines.Add((F as TJSONObject).GetValue<Integer>('start_line'));
    finally
      Doc.Free;
    end;
    Lines.Sort;
    var Got: string:= '';
    for var L: Integer in Lines do
      Got:= Got + IntToStr(L) + ',';
    Assert.AreEqual(MarkedLines(FIRE_MARK), Got, RULE_ID + ' lines');
  finally
    Lines.Free;
  end;
end;

procedure TDLTV169Inbox3IfThenArmsTest.FixtureHasBothShapes;
begin
  var Fire: string:= MarkedLines(FIRE_MARK);
  Assert.AreNotEqual('', Fire, 'fixture has {FIRE} lines');
  Assert.IsTrue(MarkedLines(IF_MARK).Length > Fire.Length, 'fixture has if/else lines that must stay silent');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169Inbox3IfThenArmsTest);

end.