unit DLT.T2a3.CaseDataflow;

/// <summary>The CFG models a `case` statement's SELECTOR and its ELSE ARM: function-result-not-set stays silent
/// when every arm (else included) assigns Result, write-only-local stays silent for a local read in the selector
/// or only in the else body, and BOTH rules still fire where they must (positive controls cases 2 and 5).</summary>
/// <remarks>Twin of tests\autotest\run_case_dataflow.ps1 (6 checks -> 6 tests, same expectations). Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_case_dataflow.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CaseDataflowTest = class
  strict private
    FWork: string;
    function Findings(const pName, pRule: string; const pBody: array of string): TDLFindings;
    function Hits(const pFindings: TDLFindings; const pPattern: string): Integer;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Case 1: lint emitted parseable JSON.</summary>
    [Test] procedure Case1JsonParses;
    /// <summary>Case 1: no function-result-not-set when the else arm assigns Result.</summary>
    [Test] procedure Case1ElseAssignsResultSilent;
    /// <summary>Case 2: function-result-not-set STILL fires without an else arm (positive control).</summary>
    [Test] procedure Case2NoElseStillFires;
    /// <summary>Case 3: no write-only-local for a variable read by the selector.</summary>
    [Test] procedure Case3SelectorReadSilent;
    /// <summary>Case 4: no write-only-local for a variable read only in the else body.</summary>
    [Test] procedure Case4ElseBodyReadSilent;
    /// <summary>Case 5: write-only-local STILL fires for a truly unread local (positive control).</summary>
    [Test] procedure Case5NeverReadStillFires;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.T2a3.Util,
  DLT.WorkDir;

function TDLT2a3CaseDataflowTest.Findings(const pName, pRule: string; const pBody: array of string): TDLFindings;
begin
  var Path: string:= TPath.Combine(FWork, pName + '.pas');
  TT2a3.Put(Path, pBody);
  Result:= TDLJson.Findings(TDLEngine.Run(['lint', Path, '--rule', pRule, '--json'], FWork).StdOut);
end;

function TDLT2a3CaseDataflowTest.Hits(const pFindings: TDLFindings; const pPattern: string): Integer;
begin
  // Filtered by message, not by count: `lint --rule X` also lets some other rules through (magic-literal fires on the case labels).
  Result:= 0;
  for var F: TDLFinding in pFindings.Items do
    if TT2a3.Rx(F.Message, pPattern) then
      Inc(Result);
end;

procedure TDLT2a3CaseDataflowTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-casedf');
end;

procedure TDLT2a3CaseDataflowTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CaseDataflowTest.Case1JsonParses;
begin
  var F: TDLFindings:= Findings('CaseElseAllArms', 'function-result-not-set', ['unit CaseElseAllArms;', '', 'interface', '',
    'type', '  TKind = (kA, kB, kC);', '', 'function ValueOf(const AKind: TKind): Integer;', '', 'implementation', '',
    'function ValueOf(const AKind: TKind): Integer;', 'begin', '  case AKind of', '    kA: Result := 1;', '    kB: Result := 2;',
    '  else', '    Result := 3;', '  end;', 'end;', '', 'end.']);
  Assert.IsTrue(F.Parsed, 'lint output is not a JSON array');
end;

procedure TDLT2a3CaseDataflowTest.Case1ElseAssignsResultSilent;
begin
  // Result is Integer on purpose: a managed return type (string) opts out of this rule via IsManagedType.
  var F: TDLFindings:= Findings('CaseElseAllArms', 'function-result-not-set', ['unit CaseElseAllArms;', '', 'interface', '',
    'type', '  TKind = (kA, kB, kC);', '', 'function ValueOf(const AKind: TKind): Integer;', '', 'implementation', '',
    'function ValueOf(const AKind: TKind): Integer;', 'begin', '  case AKind of', '    kA: Result := 1;', '    kB: Result := 2;',
    '  else', '    Result := 3;', '  end;', 'end;', '', 'end.']);
  Assert.AreEqual(0, Hits(F, 'Function Result'), F.Summary);
end;

procedure TDLT2a3CaseDataflowTest.Case2NoElseStillFires;
begin
  var F: TDLFindings:= Findings('CaseNoElseGap', 'function-result-not-set', ['unit CaseNoElseGap;', '', 'interface', '',
    'type', '  TKind = (kA, kB, kC);', '', 'function ValueOf(const AKind: TKind): Integer;', '', 'implementation', '',
    'function ValueOf(const AKind: TKind): Integer;', 'begin', '  case AKind of', '    kA: Result := 1;', '    kB: Result := 2;',
    '  end;', 'end;', '', 'end.']);
  Assert.IsTrue(Hits(F, 'Function Result') >= 1, 'no finding: ' + F.Summary);
end;

procedure TDLT2a3CaseDataflowTest.Case3SelectorReadSilent;
begin
  var F: TDLFindings:= Findings('CaseSelectorRead', 'write-only-local', ['unit CaseSelectorRead;', '', 'interface', '',
    'procedure Classify(const AInput: Integer);', '', 'implementation', '', 'procedure Classify(const AInput: Integer);',
    'var', '  LKind: Integer;', 'begin', '  LKind := AInput;', '  case LKind of', '    0: Writeln(''zero'');',
    '    1: Writeln(''one'');', '  end;', 'end;', '', 'end.']);
  Assert.AreEqual(0, Hits(F, 'LKind'), F.Summary);
end;

procedure TDLT2a3CaseDataflowTest.Case4ElseBodyReadSilent;
begin
  // The sharp one: passes only if the else BODY (not just the else edge) is in the graph.
  var F: TDLFindings:= Findings('CaseElseBodyRead', 'write-only-local', ['unit CaseElseBodyRead;', '', 'interface', '',
    'procedure Report(const AInput: Integer);', '', 'implementation', '', 'procedure Report(const AInput: Integer);',
    'var', '  LOnlyInElse: Integer;', 'begin', '  LOnlyInElse := AInput * 2;', '  case AInput of', '    0: Writeln(''zero'');',
    '  else', '    Writeln(LOnlyInElse);', '  end;', 'end;', '', 'end.']);
  Assert.AreEqual(0, Hits(F, 'LOnlyInElse'), F.Summary);
end;

procedure TDLT2a3CaseDataflowTest.Case5NeverReadStillFires;
begin
  var F: TDLFindings:= Findings('CaseNeverRead', 'write-only-local', ['unit CaseNeverRead;', '', 'interface', '',
    'procedure Ignore(const AInput: Integer);', '', 'implementation', '', 'procedure Ignore(const AInput: Integer);',
    'var', '  LNeverRead: Integer;', 'begin', '  LNeverRead := AInput;', '  case AInput of', '    0: Writeln(''zero'');',
    '  else', '    Writeln(''other'');', '  end;', 'end;', '', 'end.']);
  Assert.IsTrue(Hits(F, 'LNeverRead') >= 1, 'no finding: ' + F.Summary);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CaseDataflowTest);

end.
