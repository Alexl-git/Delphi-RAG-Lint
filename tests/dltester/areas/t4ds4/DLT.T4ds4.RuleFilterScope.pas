unit DLT.T4ds4.RuleFilterScope;

/// <summary>Twin of run_rule_filter_scope.ps1: --rule covers BOTH rule registries (built-in AST checks and external query rules) and really filters: a query-rule id (bare-except) is accepted and returns only itself, a built-in id (write-only-local) leaks no query-rule finding, an unknown id exits 2 and the known-rules list names both kinds and declares more than 100 rules.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner Check names). Fixture unit written in Delphi; every engine call is a spawned engine with --rules-dir = this tree rules folder; output = stdout + stderr (2&gt;&amp;1). Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rule_filter_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4RuleFilterScopeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..8] of string = (
    'fixture yields a QUERY-rule finding (bare-except) with no filter',
    'a query-rule id is accepted by --rule',
    'filtering to a query rule returns ONLY that rule',
    'filtering to a built-in does NOT leak query-rule findings',
    'every id returned under --rule write-only-local IS write-only-local',
    'an unknown rule still exits 2',
    'the known-rules list includes QUERY rules',
    'the known-rules list includes BUILT-IN rules',
    'the known-rules list is bigger than the old hand-kept built-in list (~90)');
  SRC_TEXT =
    'unit uRuleFilter;'#10'interface'#10'procedure P;'#10'implementation'#10'procedure P;'#10'var'#10'  Unused: Integer;'#10'begin'#10 +
    '  Unused := 1;'#10'  try'#10'    Writeln(''a'');'#10'  except'#10'    Writeln(''b'');'#10'  end;'#10'end;'#10'end.'#10;
  KNOWN_MIN = 100;

/// <summary>The runner's RuleIds: the sorted unique rule ids of a lint text output, joined by a comma.</summary>
function RuleIds(const pText: string): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupIgnore;
    for var M: TMatch in TRegEx.Matches(pText, '\[(?:info|hint|warning|error)\]\s+([a-z0-9-]+):', [roIgnoreCase]) do
      L.Add(M.Groups[1].Value);
    L.Delimiter:= ',';
    L.StrictDelimiter:= True;
    Result:= L.DelimitedText;
  finally
    L.Free;
  end;
end;

procedure TDLT4ds4RuleFilterScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4filterscope');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    var Src: string:= Fx.P('uRuleFilter.pas');
    TT4s4.Put(Src, SRC_TEXT);
    var All: string:= RuleIds(TT3.Go(Fx, ['lint', Src, '--rules-dir', Rules]).Both);
    FRec.Add(IDS[0], (',' + All + ',').Contains(',bare-except,'), 'unfiltered rule ids: ' + All);
    var Q: string:= TT3.Go(Fx, ['lint', Src, '--rule', 'bare-except', '--rules-dir', Rules]).Both;
    FRec.Add(IDS[1], not TT4s4.Rx(Q, 'unknown rule'), '');
    FRec.Add(IDS[2], RuleIds(Q) = 'bare-except', 'got: ' + RuleIds(Q));
    var IdsB: string:= RuleIds(TT3.Go(Fx, ['lint', Src, '--rule', 'write-only-local', '--rules-dir', Rules]).Both);
    FRec.Add(IDS[3], not (',' + IdsB + ',').Contains(',bare-except,'), 'got: ' + IdsB);
    FRec.Add(IDS[4], (IdsB = '') or (IdsB = 'write-only-local'), 'got: ' + IdsB);
    var U: TDLProcResult:= TT3.Go(Fx, ['lint', Src, '--rule', 'no-such-rule-xyz', '--rules-dir', Rules]);
    FRec.Add(IDS[5], U.ExitCode = 2, 'exit=' + IntToStr(U.ExitCode));
    FRec.Add(IDS[6], TT4s4.Rx(U.Both, 'bare-except'), '');
    FRec.Add(IDS[7], TT4s4.Rx(U.Both, 'write-only-local'), '');
    var DeclM: TMatch:= TRegEx.Match(U.Both, 'known rules \((\d+)\)', [roIgnoreCase]);
    var Decl: string:= if DeclM.Success then DeclM.Groups[1].Value else '';  // no "known rules (N)": the count check fails on ''
    FRec.Add(IDS[8], StrToIntDef(Decl, 0) > KNOWN_MIN, 'declared=' + Decl);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4RuleFilterScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4RuleFilterScopeTest.T1ScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ScopeCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4RuleFilterScopeTest);

end.
