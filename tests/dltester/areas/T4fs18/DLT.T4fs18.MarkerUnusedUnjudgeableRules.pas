unit DLT.T4fs18.MarkerUnusedUnjudgeableRules;

/// <summary>Twin of run_marker_unused_unjudgeable_rules.ps1: a file-scoped `lint` must not call a dl:ok marker unused when the marker's rule is one that run cannot evaluate (docs\INBOX-lint-file-duplicate-code-marker.md, 2026-10-14). `lint &lt;file&gt;` computes duplicate-code WITHIN the file only, so a dl:ok duplicate-code on a cross-file pair is never accounted by the per-file run and used to be reported as review-marker-unused while lint-all honoured it. Checks: the cross-file pair is a lint-all answer only; a hashed marker on the anchor is live for lint-all and NOT unused per file; with no index a project-rule marker (unused-public-symbol) is not judged by the per-file run; two positive controls (a file-scope marker on an unrelated line IS unused per file; lint-all still judges a planted duplicate-code marker).</summary>
/// <remarks>Twin of run_marker_unused_unjudgeable_rules.ps1, check for check: 10 checks. The fixture (two units holding one routine body under two names, long enough for duplicate-code) is written verbatim from the runner into a scratch folder and indexed with a spawned private engine; lint-all writes its --output file into the scratch folder (the runner's goes to the user TEMP). Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_unused_unjudgeable_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18MarkerUnusedUnjudgeableTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the runner's script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18MarkerUnjudgeableCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common;

/// <summary>The runner's UnitSource: one routine body long enough for duplicate-code (over the 150-token default since 1.68; about 220 tokens) under a unit and routine name.</summary>
function UnitSource(const pName, pProc: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'procedure ' + pProc + '(var A, B, C: Integer);'#10#10'implementation'#10#10'procedure ' + pProc + '(var A, B, C: Integer);'#10 +
    'begin'#10'  A := B + C * 2 - 7;'#10'  B := A - C + 11 * B;'#10'  C := A * B - 13 + C;'#10'  if A > B then A := A - B else B := B - A;'#10 +
    '  if B > C then B := B - C else C := C - B;'#10'  if C > A then C := C - A else A := A - C;'#10'  A := A + B + C + 17;'#10'  B := B * 3 + A - C;'#10 +
    '  C := C * 5 + B - A;'#10'  if A + B > C * 2 then C := A + B else A := C - B;'#10 +
    '  while A < 100 do'#10 +
    '  begin'#10 +
    '    A := A + B;'#10 +
    '    if A mod 2 = 0 then B := B + 1;'#10 +
    '  end;'#10 +
    '  for A := 1 to 10 do'#10 +
    '    C := C + A * B;'#10 +
    '  repeat'#10 +
    '    B := B - 1;'#10 +
    '  until B <= 0;'#10 +
    '  case A of'#10 +
    '    1: B := 2;'#10 +
    '    2: C := 3;'#10 +
    '  else A := 0;'#10 +
    '  end;'#10 +
    'end;'#10#10'end.'#10;
end;

/// <summary>PowerShell -match on a text, case-insensitive, no multiline anchors.</summary>
function Hit(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

/// <summary>The runner's Relevant: the lines of an output that name a marker rule or a finding of interest, joined by ' || '.</summary>
function Relevant(const pOut: string): string;
begin
  Result:= '';
  for var L: string in pOut.Split([#10]) do
    if Hit(L, 'review-marker|duplicate-code:|self-assignment:|unused-public-symbol:') then
      Result:= Result + (if Result = '' then '' else ' || ') + L;
end;

/// <summary>Appends text to line pLine (1-based) of a file and writes it back as ASCII (the runner's ReadAllLines / WriteAllLines).</summary>
procedure AppendToLine(const pPath: string; pLine: Integer; const pText: string);
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  Lines[pLine - 1]:= Lines[pLine - 1] + pText;
  TFile.WriteAllLines(pPath, Lines, TEncoding.ASCII);
end;

procedure TDLT4fs18MarkerUnusedUnjudgeableTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-markerunjudged');
  try
    var Db: string:= Fx.P('probe.sqlite');
    var PasA: string:= Fx.P('uDupA.pas');
    var PasB: string:= Fx.P('uDupB.pas');
    Fx.Put('uDupA.pas', UnitSource('uDupA', 'StepA'));
    Fx.Put('uDupB.pas', UnitSource('uDupB', 'StepB'));
    var Ix: Integer:= TT3.Go(Fx, ['index', Fx.Work, '--db', Db]).ExitCode;
    FRec.Add('fixture indexed', Ix = 0, '');

    var LintAll: TFunc<string> :=
      function: string
      begin
        Result:= TT3.Go(Fx, ['lint-all', '--output', Fx.P('lintall.txt'), '--db', Db]).StdOut.Replace(#13#10, #10);
      end;
    var LintFile: TFunc<string, Boolean, string> :=
      function(pPath: string; pNoDb: Boolean): string
      begin
        Result:= (if pNoDb then TT3.Go(Fx, ['lint', pPath]) else TT3.Go(Fx, ['lint', pPath, '--db', Db])).StdOut.Replace(#13#10, #10);
      end;

    // ---- 1. KNOWN-FIRING: the cross-file pair is a lint-all answer only
    var All: string:= LintAll();
    var DupLine: string:= '';
    for var L: string in All.Split([#10]) do
      if (DupLine = '') and Hit(L, 'duplicate-code:') then
        DupLine:= L;
    FRec.Add('lint-all reports duplicate-code', DupLine <> '', DupLine);
    if DupLine = '' then Exit;
    var M: TMatch:= TRegEx.Match(DupLine, '^(.*\.pas):(\d+):');
    var AnchorFile: string:= M.Groups[1].Value;
    var AnchorLine: Integer:= StrToIntDef(M.Groups[2].Value, 0);
    var R: string:= LintFile(AnchorFile, False);
    FRec.Add('per-file lint does NOT report the cross-file pair', not Hit(R, 'duplicate-code:'), Relevant(R));

    // ---- 2. a hashed marker on the anchor: live for lint-all, NOT unused per file
    AppendToLine(AnchorFile, AnchorLine, '  // dl:ok duplicate-code -- REVIEWED 2026-10-14: fixture pair');
    All:= LintAll();
    var Hm: TMatch:= TRegEx.Match(All, 're-mark it as duplicate-code@([0-9a-f]{4})', [roIgnoreCase]);
    FRec.Add('lint-all names the hash for the hashless marker', Hm.Success, Relevant(All));
    var Lines: TArray<string>:= TFile.ReadAllLines(AnchorFile);
    Lines[AnchorLine - 1]:= Lines[AnchorLine - 1].Replace('dl:ok duplicate-code --', 'dl:ok duplicate-code@' + Hm.Groups[1].Value + ' --');
    TFile.WriteAllLines(AnchorFile, Lines, TEncoding.ASCII);
    All:= LintAll();
    FRec.Add('lint-all: duplicate-code suppressed', not Hit(All, 'duplicate-code:'), Relevant(All));
    FRec.Add('lint-all: no review-marker-* on the marker', not Hit(All, 'review-marker-(unused|stale)'), Relevant(All));
    R:= LintFile(AnchorFile, False);
    FRec.Add('lint <file> --db: NO review-marker-unused on line *', not Hit(R, 'review-marker-unused'), 'line ' + IntToStr(AnchorLine) + ' ' + Relevant(R));

    // ---- 3. no index: a project-rule marker is not judged by the per-file run
    AppendToLine(PasA, 5, '  // dl:ok unused-public-symbol -- REVIEWED 2026-10-14: fixture');
    R:= LintFile(PasA, True);
    FRec.Add('lint <file> (no --db): NO review-marker-unused for unused-public-symbol', not Hit(R, 'uDupA\.pas:5:.*review-marker-unused'), Relevant(R));

    // ---- 4. POSITIVE CONTROL: a file-scope marker on an unrelated line IS unused per file
    AppendToLine(PasA, 3, '  // dl:ok self-assignment -- planted on an unrelated line');
    R:= LintFile(PasA, False);
    FRec.Add('review-marker-unused fires on uDupA.pas:3', Hit(R, 'uDupA\.pas:3:.*review-marker-unused'), Relevant(R));

    // ---- 5. POSITIVE CONTROL: lint-all still judges duplicate-code markers
    AppendToLine(PasB, 1, '  // dl:ok duplicate-code -- planted on an unrelated line');
    All:= LintAll();
    FRec.Add('lint-all reports the planted duplicate-code marker unused', Hit(All, 'uDupB\.pas:1:.*review-marker-unused'), Relevant(All));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18MarkerUnusedUnjudgeableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18MarkerUnusedUnjudgeableTest.T1S18MarkerUnjudgeableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18MarkerUnjudgeableCheck', ['fixture indexed', 'lint-all reports duplicate-code', 'per-file lint does NOT report the cross-file pair',
    'lint-all names the hash for the hashless marker', 'lint-all: duplicate-code suppressed', 'lint-all: no review-marker-* on the marker',
    'lint <file> --db: NO review-marker-unused on line *', 'lint <file> (no --db): NO review-marker-unused for unused-public-symbol',
    'review-marker-unused fires on uDupA.pas:3', 'lint-all reports the planted duplicate-code marker unused']);
  TDUnitX.RegisterTestFixture(TDLT4fs18MarkerUnusedUnjudgeableTest);

end.
