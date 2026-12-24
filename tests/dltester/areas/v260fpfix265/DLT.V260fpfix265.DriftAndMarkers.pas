unit DLT.V260fpfix265.DriftAndMarkers;

/// <summary>FPFIX26-5: doc-drift and a comment that never had parameter tags; review-marker-unused and a marker
/// another program's run needs.</summary>
/// <remarks>Category v260fpfix265. FPJUDGE26 counted 184 of 216 doc-drift findings on summary-only comments and 133
/// unit-used-by-no-unit markers in units a second program lists. Every test writes its own source tree and removes
/// it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Missing doc tags, and markers judged by one of several programs.</summary>
  [TestFixture]
  [Category('v260fpfix265')]
  TDLV260Fpfix265DriftAndMarkersTest = class
  strict private
    FWork: string;
    FSrc : string;
    function Rows(const pRule, pUnit: string; const pArgs: TArray<string>): string;
    function DriftOf(const pComment: string): string;
    function UnusedMarkers(pOtherLists: Boolean; const pMarker: string): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>RED: a comment with a summary only reports neither a missing param nor a missing returns.</summary>
    [Test] procedure SummaryOnlyIsNoDrift;
    /// <summary>Control (JUDGE-1): a comment that describes pA and pB reports the later pC, and the missing returns.</summary>
    [Test] procedure LaterParamFires;
    /// <summary>Control: an empty returns slot in a comment without params fires.</summary>
    [Test] procedure EmptyReturnsSlotFires;
    /// <summary>RED: a unit-used-by-no-unit marker in a unit a second program lists is not called unused.</summary>
    [Test] procedure MarkerOtherProgramNeedsIsKept;
    /// <summary>Control: the same marker where no other program lists the unit is unused.</summary>
    [Test] procedure MarkerOfOneProgramFires;
    /// <summary>Control (JUDGE-1): a dead bare-except marker in the shared unit is unused.</summary>
    [Test] procedure DeadMarkerInSharedUnitFires;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  NL = #13#10;
  DRIFT = 'doc-drift';
  UNUSED = 'review-marker-unused';
  PROG = 'program %s;' + NL + 'uses' + NL + '%s;' + NL + 'begin' + NL + 'end.' + NL;

procedure TDLV260Fpfix265DriftAndMarkersTest.Setup;
begin
  FWork:= TD1.NewWork('v260fpfix265m', FSrc);
end;

procedure TDLV260Fpfix265DriftAndMarkersTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The finding lines of pRule in pUnit from a lint-all over App.dpr's index. }
function TDLV260Fpfix265DriftAndMarkersTest.Rows(const pRule, pUnit: string; const pArgs: TArray<string>): string;
begin
  Result:= '';
  var Db: string:= TPath.Combine(FWork, 'a.sqlite');
  Assert.AreEqual(0, TD1.Spawn(['index', '--project', TPath.Combine(FSrc, 'App.dpr'), '--db', Db], FWork).ExitCode, 'index');
  var Args: TArray<string>:= ['lint-all', '--db', Db];
  Args:= Args + pArgs;
  var Text: string:= TD1.Spawn(Args, FWork).Both;
  Assert.IsTrue(TD1.M(Text, '\d+ finding'), 'lint-all ran: ' + Text);
  for var L: string in TD1.Lines(Text) do
    if TD1.M(L, pUnit + '\.pas:\d+:\d+.*' + pRule) then Result:= Result + L.Trim + NL;
end;

function TDLV260Fpfix265DriftAndMarkersTest.DriftOf(const pComment: string): string;
begin
  TD1.Put(TPath.Combine(FSrc, 'App.dpr'), Format(PROG, ['App', '  uDoc in ''uDoc.pas''']));
  TD1.Put(TPath.Combine(FSrc, 'uDoc.pas'), 'unit uDoc;' + NL + 'interface' + NL + pComment + NL +
    'function Total(pA, pB, pC: Integer): Integer;' + NL + 'implementation' + NL + 'function Total(pA, pB, pC: Integer): Integer;' + NL +
    'begin' + NL + '  Result:= pA + pB + pC;' + NL + 'end;' + NL + 'end.' + NL);
  Result:= Rows(DRIFT, 'uDoc', ['--rule', DRIFT]);
end;

procedure TDLV260Fpfix265DriftAndMarkersTest.SummaryOnlyIsNoDrift;
begin
  Assert.AreEqual('', DriftOf('/// <summary>Adds the three amounts.</summary>'));
end;

procedure TDLV260Fpfix265DriftAndMarkersTest.LaterParamFires;
begin
  var Found: string:= DriftOf('/// <summary>Adds the amounts.</summary>' + NL + '/// <param name="pA">First amount.</param>' + NL +
    '/// <param name="pB">Second amount.</param>');
  Assert.Contains(Found, 'signature param "pC" has no <param> tag');
  Assert.Contains(Found, 'has no <returns> tag');
end;

procedure TDLV260Fpfix265DriftAndMarkersTest.EmptyReturnsSlotFires;
begin
  Assert.Contains(DriftOf('/// <summary>Adds the amounts.</summary>' + NL + '/// <returns></returns>'), 'has no <returns> tag');
end;

{ App uses uBench; Tools (only written when pOtherLists) lists it and uses nothing of it. pMarker stands on uBench's unit line. }
function TDLV260Fpfix265DriftAndMarkersTest.UnusedMarkers(pOtherLists: Boolean; const pMarker: string): string;
begin
  TD1.Put(TPath.Combine(FSrc, 'App.dpr'), Format(PROG, ['App', '  uMain in ''uMain.pas'', uBench in ''shared\uBench.pas''']));
  TD1.Put(TPath.Combine(FSrc, 'uMain.pas'), 'unit uMain;' + NL + 'interface' + NL + 'procedure Go;' + NL + 'implementation' + NL +
    'uses uBench;' + NL + 'procedure Go;' + NL + 'begin' + NL + '  Bench;' + NL + 'end;' + NL + 'end.' + NL);
  TDirectory.CreateDirectory(TPath.Combine(FSrc, 'shared'));
  TDirectory.CreateDirectory(TPath.Combine(FSrc, 'tools'));
  TD1.Put(TPath.Combine(FSrc, 'shared\uBench.pas'), 'unit uBench;  // dl:ok ' + pMarker + ' -- REVIEWED 2026-12-24 kept' + NL +
    'interface' + NL + 'procedure Bench;' + NL + 'implementation' + NL + 'procedure Bench;' + NL + 'begin' + NL + 'end;' + NL + 'end.' + NL);
  TD1.Put(TPath.Combine(FSrc, 'tools\Tools.dpr'),
    Format(PROG, ['Tools', if pOtherLists then '  uBench in ''..\shared\uBench.pas''' else '  System.SysUtils']));
  Result:= Rows(UNUSED, 'uBench', []);
end;

procedure TDLV260Fpfix265DriftAndMarkersTest.MarkerOtherProgramNeedsIsKept;
begin
  Assert.AreEqual('', UnusedMarkers(True, 'unit-used-by-no-unit'));
end;

procedure TDLV260Fpfix265DriftAndMarkersTest.MarkerOfOneProgramFires;
begin
  Assert.Contains(UnusedMarkers(False, 'unit-used-by-no-unit'), UNUSED);
end;

procedure TDLV260Fpfix265DriftAndMarkersTest.DeadMarkerInSharedUnitFires;
begin
  Assert.Contains(UnusedMarkers(True, 'bare-except'), UNUSED);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260Fpfix265DriftAndMarkersTest);

end.
