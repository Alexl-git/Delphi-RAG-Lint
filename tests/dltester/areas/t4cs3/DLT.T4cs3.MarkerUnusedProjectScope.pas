unit DLT.T4cs3.MarkerUnusedProjectScope;

/// <summary>Twin of run_marker_unused_project_scope.ps1: review-marker-unused must not fire on a marker that IS suppressing a store-backed (project-scope) finding: one fixture carries a deep-inheritance marker (class metric through the store, finding path ABSOLUTE) and a self-assignment marker (file scope) and is linted by a RELATIVE, an ABSOLUTE and a forward-slash spelling of the same path -- both suppressed, neither reported unused; and a marker planted on an unrelated line IS still reported unused (the detector is alive).</summary>
/// <remarks>21 runner checks -> 21 tests, 1:1 (ids = the runner Check names; the per-spelling checks carry the [RELATIVE] / [ABSOLUTE] / [FORWARD-SLASH] tag). Spawned hermetic engine: index, lint (cwd = the fixture folder), allow --apply; the DB sits in the fixture folder as in the runner. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_unused_project_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3MarkerUnusedProjectScopeTest = class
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
    procedure T1MarkerUnusedProjectScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4cs3.Common;

const
  ID_INDEXED = 'fixture indexed';
  ID_DEEP = 'deep-inheritance fires on line 13 (store-backed)';
  ID_SELF = 'self-assignment fires on line 21 (file-scope)';
  ID_ABS = 'the store-backed finding is printed with an ABSOLUTE path (the two spellings this pins)';
  ID_ALLOW_DEEP = 'allow deep-inheritance --apply exits 0';
  ID_ALLOW_SELF = 'allow self-assignment --apply exits 0';
  ID_TWO = 'two markers written';
  ID_UNUSED = 'review-marker-unused fires on the planted line 6';
  ID_NOTREAL = 'and still NOT on the two real markers';
  DEEP_LINE = 13;
  SELF_LINE = 21;
  TAGS: array[0..2] of string = ('RELATIVE', 'ABSOLUTE', 'FORWARD-SLASH');
  KINDS: array[0..3] of string = ('deep-inheritance suppressed', 'self-assignment suppressed',
    'NO review-marker-unused for the store-backed marker', 'NO review-marker-unused for the file-scope marker');

/// <summary>The id of a per-spelling check: "[TAG] kind".</summary>
function SpellId(pTag, pKind: Integer): string;
begin
  if (pTag < 0) or (pTag > High(TAGS)) or (pKind < 0) or (pKind > High(KINDS)) then
    Exit('?');
  Result:= '[' + TAGS[pTag] + '] ' + KINDS[pKind];
end;

/// <summary>Lints one spelling of the fixture path with the fixture folder as cwd.</summary>
function LintAs(pFx: TC4Fx; const pDb, pSpelling: string): string;
begin
  Result:= TT4cs3.Eng(pFx, ['lint', pSpelling, '--db', pDb]).StdOut;
end;

/// <summary>Whether a finding of the rule is printed on the line (a "file:line:col" prefix).</summary>
function HasAt(const pOut, pRule: string; pLine: Integer): Boolean;
begin
  Result:= TT4cs3.Rx(pOut, 'uProbe\.pas:' + IntToStr(pLine) + ':\d+.*' + pRule);
end;

procedure TDLT4cs3MarkerUnusedProjectScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3projscope');
  try
    var Pas: string:= Fx.P('uProbe.pas');
    var Db: string:= Fx.P('probe.sqlite');
    var Src: string:= 'unit uProbe;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TA0 = class(TObject) end;'#13#10'  TA1 = class(TA0) end;'#13#10 +
      '  TA2 = class(TA1) end;'#13#10'  TA3 = class(TA2) end;'#13#10'  TA4 = class(TA3) end;'#13#10'  TA5 = class(TA4) end;'#13#10'  TA6 = class(TA5) end;'#13#10 +
      '  TA7 = class(TA6) end;'#13#10#13#10'procedure Nudge(var B: Integer);'#13#10#13#10'implementation'#13#10#13#10'procedure Nudge(var B: Integer);'#13#10 +
      'begin'#13#10'  B:= B;'#13#10'end;'#13#10#13#10'end.'#13#10;
    for var I: Integer:= 0 to High(TAGS) do
      for var K: Integer:= 0 to High(KINDS) do
        FRec.Add(SpellId(I, K), False, 'never ran');
    TFile.WriteAllText(Pas, Src, TEncoding.ASCII);
    FRec.Add(ID_INDEXED, TT4cs3.Eng(Fx, ['index', Fx.Work, '--db', Db]).ExitCode = 0);
    var R: string:= LintAs(Fx, Db, 'uProbe.pas');
    FRec.Add(ID_DEEP, HasAt(R, 'deep-inheritance', DEEP_LINE));
    FRec.Add(ID_SELF, HasAt(R, 'self-assignment', SELF_LINE));
    var DeepLine: string:= '';
    for var L: string in R.Split([#10]) do
      if (DeepLine = '') and L.Contains('deep-inheritance') then
        DeepLine:= L;
    FRec.Add(ID_ABS, TT4cs3.Rx(DeepLine, '^[A-Za-z]:\\'), 'line=' + DeepLine);
    FRec.Add(ID_ALLOW_DEEP, TT4cs3.Eng(Fx, ['allow', Pas, '--fix-line', IntToStr(DEEP_LINE), '--fix-rule', 'deep-inheritance', '--apply']).ExitCode = 0);
    FRec.Add(ID_ALLOW_SELF, TT4cs3.Eng(Fx, ['allow', Pas, '--fix-line', IntToStr(SELF_LINE), '--fix-rule', 'self-assignment', '--apply']).ExitCode = 0);
    var Marked: Integer:= 0;
    for var L: string in TFile.ReadAllLines(Pas) do
      if L.Contains('dl:ok') then
        Inc(Marked);
    FRec.Add(ID_TWO, Marked = 2, 'markers=' + IntToStr(Marked));
    var Spellings: TArray<string>:= ['uProbe.pas', Pas, Pas.Replace('\', '/')];
    for var I: Integer:= 0 to High(Spellings) do
    begin
      R:= LintAs(Fx, Db, Spellings[I]);
      FRec.Add(SpellId(I, 0), not TT4cs3.Rx(R, 'deep-inheritance:'), R);
      FRec.Add(SpellId(I, 1), not TT4cs3.Rx(R, 'self-assignment:'), R);
      FRec.Add(SpellId(I, 2), not HasAt(R, 'review-marker-unused', DEEP_LINE), R);
      FRec.Add(SpellId(I, 3), not HasAt(R, 'review-marker-unused', SELF_LINE), R);  // dl:ok magic-literal@2aed -- REVIEWED 2026-12-06 DTEST4C: expected marker count, line index and spelling/kind indexes copied 1:1 from the runner checks
    end;
    var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
    Lines[5]:= Lines[5] + '  // dl:ok self-assignment -- planted on an unrelated line';
    TFile.WriteAllLines(Pas, Lines, TEncoding.ASCII);
    R:= LintAs(Fx, Db, 'uProbe.pas');
    FRec.Add(ID_UNUSED, HasAt(R, 'review-marker-unused', 6), R);
    FRec.Add(ID_NOTREAL, not HasAt(R, 'review-marker-unused', DEEP_LINE) and not HasAt(R, 'review-marker-unused', SELF_LINE), R);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3MarkerUnusedProjectScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3MarkerUnusedProjectScopeTest.T1MarkerUnusedProjectScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerUnusedProjectScopeCheck', [
    ID_INDEXED,
    ID_DEEP,
    ID_SELF,
    ID_ABS,
    ID_ALLOW_DEEP,
    ID_ALLOW_SELF,
    ID_TWO,
    SpellId(0, 0),
    SpellId(0, 1),
    SpellId(0, 2),
    SpellId(0, 3),  // dl:ok magic-literal@7d42 -- REVIEWED 2026-12-06 DTEST4C: expected marker count, line index and spelling/kind indexes copied 1:1 from the runner checks
    SpellId(1, 0),
    SpellId(1, 1),
    SpellId(1, 2),
    SpellId(1, 3),  // dl:ok magic-literal@aac9 -- REVIEWED 2026-12-06 DTEST4C: expected marker count, line index and spelling/kind indexes copied 1:1 from the runner checks
    SpellId(2, 0),
    SpellId(2, 1),
    SpellId(2, 2),
    SpellId(2, 3),  // dl:ok magic-literal@a42d -- REVIEWED 2026-12-06 DTEST4C: expected marker count, line index and spelling/kind indexes copied 1:1 from the runner checks
    ID_UNUSED,
    ID_NOTREAL]);
  TDUnitX.RegisterTestFixture(TDLT4cs3MarkerUnusedProjectScopeTest);

end.