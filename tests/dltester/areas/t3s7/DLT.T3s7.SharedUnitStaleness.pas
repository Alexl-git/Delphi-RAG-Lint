unit DLT.T3s7.SharedUnitStaleness;

/// <summary>Twin of run_shared_unit_staleness.ps1 (shared-unit docs, task 4): two projects with their own index DBs share one directory of units marked `// dl:shared ProjA, ProjB`. Asserts CONVERGENCE of the managed `Called from:` / `Used in units:` blocks: A documents, B still sees real drift, B documents and the block becomes the UNION of both projects' callers, A adopts its entry once (project tags), after that neither project sees drift nor writes again; plus the controls (an unmarked unit, a `?` entry, an in-closure deletion, intrinsic drift, a truncated STORED line stay drift), the never-truncated marked unit (7 callers, 16 `Used in units`), the empty-render case, the marker-leak regressions and the second writer entry point `lint-all --fix`.</summary>
/// <remarks>35 runner checks -> 35 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go; stdout only where the runner discarded stderr): the checks depend on fresh-process index state per call. The fixture is written into a scratch folder under the run root (shared\, a\ and b\ with `_D-RAG\drag-lint-project.json` ownRoots, DBs a\_D-RAG\A.sqlite and b\_D-RAG\B.sqlite) and the runner's own units are reproduced byte for byte. The runner's step of copying the dll-win64 DLLs next to its -Exe is not part of the contract and is not twinned. Category t3s7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shared_unit_staleness.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s7')]
  TDLT3s7SharedUnitStalenessTest = class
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
    procedure T1StalenessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T3s1.Common;

const
  /// <summary>Callers of BusyRoutine in project A (above the docs.max_callers display cap of 5).</summary>
  BUSY_CALLERS = 7;
  /// <summary>A-only units that use MarkType (above the DocDisplayCount threshold of 15).</summary>
  TYPE_USERS = 16;

type
  /// <summary>The two projects' databases and the shared folder of one run.</summary>
  TStale = record
    Fx: TC4Fx;
    Sh: string;
    DbA: string;
    DbB: string;
  end;

/// <summary>Writes one shared unit (the runner's New-SharedUnit): marked units carry the dl:shared marker on the unit line.</summary>
procedure NewShared(const pS: TStale; const pName, pRoutine: string; pMarked: Boolean);
begin
  var Mark: string:= (if pMarked then '   // dl:shared ProjA, ProjB' else '');
  pS.Fx.Put('shared\' + pName + '.pas', 'unit ' + pName + ';' + Mark + #10#10'interface'#10#10'procedure ' + pRoutine + ';'#10#10'implementation'#10#10'procedure ' + pRoutine + ';'#10'begin'#10'end;'#10#10'end.');
end;

/// <summary>Index each folder into the DB, in order (the runner's Reindex).</summary>
procedure Reindex(const pS: TStale; const pDb: string; const pDirs: array of string);
begin
  for var D: string in pDirs do
    TT3.Go(pS.Fx, ['index', D, '--db', pDb]);
end;

/// <summary>Reindexes the shared folder into both project DBs (A first, then B).</summary>
procedure ReindexBoth(const pS: TStale);
begin
  Reindex(pS, pS.DbA, [pS.Sh]);
  Reindex(pS, pS.DbB, [pS.Sh]);
end;

/// <summary>lint-all --fix --apply on one project DB (a loose dir index opts out of the compile gate, 1.52 BK-GATE B23), then both DBs are reindexed.</summary>
procedure FixAll(const pS: TStale; const pDb: string);
begin
  TT3.Go(pS.Fx, ['lint-all', '--output', pS.Fx.P('lintall.txt'), '--db', pDb, '--fix', '--apply', '--no-compile-gate', '--no-backup']);
  ReindexBoth(pS);
end;
/// <summary>`document --unit ... --apply --no-backup` on one shared unit.</summary>
procedure DocApply(const pS: TStale; const pDb, pUnit: string);
begin
  TT3.Go(pS.Fx, ['document', '--unit', TPath.Combine(pS.Sh, pUnit + '.pas'), '--db', pDb, '--apply', '--no-backup']);
end;

/// <summary>The edit count `document --unit` (dry run) reports: the number before "edit(s)" on the "decl(s)" line; 0 when the line is absent.</summary>
function DocEditCount(const pS: TStale; const pDb, pUnit: string): Integer;
begin
  var O: string:= TRegEx.Replace(TT3.Go(pS.Fx, ['document', '--unit', TPath.Combine(pS.Sh, pUnit + '.pas'), '--db', pDb]).StdOut, '</?para>', '');
  var M: TMatch:= TRegEx.Match(O, 'decl\(s\)[^,]*,\s*(\d+)\s*edit\(s\)', [roIgnoreCase]);
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else 0);
end;

/// <summary>Number of lint-all stdout lines that are doc-drift / doc-engine-refresh findings on the unit's file.</summary>
function DriftCount(const pS: TStale; const pDb, pUnit: string): Integer;
begin
  Result:= 0;
  var O: string:= TT3.Go(pS.Fx, ['lint-all', '--output', pS.Fx.P('lintall.txt'), '--db', pDb, '--quiet']).StdOut;
  for var L: string in O.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, 'doc-drift|doc-engine-refresh') and C4Rx(L, '\\' + TRegEx.Escape(pUnit) + '\.pas:') then
      Inc(Result);
end;

/// <summary>The first line of the unit that carries the doc label (a ///, an optional para wrapper), para tags removed and trimmed; empty when none.</summary>
function BlockLine(const pS: TStale; const pUnit, pLabel: string): string;
begin
  Result:= '';
  for var L: string in TFile.ReadAllLines(TPath.Combine(pS.Sh, pUnit + '.pas')) do
    if C4Rx(L, '///\s*(<para>)?\s*' + pLabel) then
    begin
      Result:= Trim(TRegEx.Replace(L, '</?para>', ''));
      Exit;
    end;
end;

/// <summary>Reads a shared unit with the para wrappers removed (the runner's -replace '&lt;/?para&gt;').</summary>
function ReadStripped(const pS: TStale; const pUnit: string): string;
begin
  Result:= TRegEx.Replace(TFile.ReadAllText(TPath.Combine(pS.Sh, pUnit + '.pas')), '</?para>', '');
end;

/// <summary>Writes a shared unit back as ASCII.</summary>
procedure WriteShared(const pS: TStale; const pUnit, pText: string);
begin
  TFile.WriteAllText(TPath.Combine(pS.Sh, pUnit + '.pas'), pText, TEncoding.ASCII);
end;

procedure TDLT3s7SharedUnitStalenessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var S: TStale;
  S.Fx:= TC4Fx.Create('t3s7shared');
  try
    S.Sh:= S.Fx.P('shared');
    TDirectory.CreateDirectory(S.Sh);
    TDirectory.CreateDirectory(S.Fx.P('a\_D-RAG'));
    TDirectory.CreateDirectory(S.Fx.P('b\_D-RAG'));
    NewShared(S, 'Marked', 'MarkedRoutine', True);
    NewShared(S, 'Plain', 'PlainRoutine', False);
    NewShared(S, 'MarkQ', 'MarkQRoutine', True);
    NewShared(S, 'MarkDel', 'MarkDelRoutine', True);
    NewShared(S, 'MarkInt', 'MarkIntRoutine', True);
    NewShared(S, 'Busy', 'BusyRoutine', True);
    NewShared(S, 'MarkTrunc', 'MarkTruncRoutine', True);
    NewShared(S, 'MarkFix', 'MarkFixRoutine', True);
    // the 'Used in units:' label is a SECOND capped inbound site (DocDisplayCount, >15 total -> 10 shown)
    S.Fx.Put('shared\MarkType.pas', 'unit MarkType;   // dl:shared ProjA, ProjB'#10#10'interface'#10#10'type'#10'  TMarkType = class'#10'  end;'#10#10'implementation'#10#10'end.');
    // project A calls everything and calls Busy SEVEN times (the display cap is 5)
    var ABody: string:= 'unit AOnly;'#10#10'interface'#10#10'procedure CallFromA;'#10#10'implementation'#10#10'uses Marked, Plain, MarkQ, MarkDel, MarkInt, Busy, MarkTrunc, MarkFix;'#10#10 +
      'procedure CallFromA;'#10'begin'#10'  MarkedRoutine;'#10'  PlainRoutine;'#10'  MarkQRoutine;'#10'  MarkDelRoutine;'#10'  MarkIntRoutine;'#10'  MarkTruncRoutine;'#10'  MarkFixRoutine;'#10'end;'#10;
    var Callers: TArray<string>:= nil;
    for var I: Integer:= 1 to BUSY_CALLERS do
      Callers:= Callers + [Format('procedure BusyCaller%d;'#10'begin'#10'  BusyRoutine;'#10'end;'#10#10, [I])];
    ABody:= ABody + string.Join('', Callers) + 'end.'#10;
    S.Fx.Put('a\AOnly.pas', ABody);
    // 16 A-only units referencing TMarkType, so its 'Used in units:' total clears the >15 threshold
    for var I: Integer:= 1 to TYPE_USERS do
    begin
      var Nm: string:= Format('AUser%.2d', [I]);
      S.Fx.Put('a\' + Nm + '.pas', 'unit ' + Nm + ';'#10#10'interface'#10#10'uses MarkType;'#10#10'var'#10'  G' + Nm + ' : TMarkType;'#10#10'implementation'#10#10'end.');
    end;
    S.Fx.Put('b\BOnly.pas', 'unit BOnly;'#10#10'interface'#10#10'procedure CallFromB;'#10#10'implementation'#10#10'uses Marked, Plain, MarkFix, MarkTrunc;'#10#10'procedure CallFromB;'#10'begin'#10 +
      '  MarkedRoutine;'#10'  PlainRoutine;'#10'  MarkFixRoutine;'#10'  { B must CALL this one, or its fresh render is empty and the empty-render'#10 +
      '    preservation rule (2026-08-14) decides before IsTruncated is ever reached --'#10'    which is what the truncation case is supposed to be testing. Two rules'#10 +
      '    tangled in one fixture is how the ORIGINAL truncation assertion came to pass'#10'    for the wrong reason in the first place. }'#10'  MarkTruncRoutine;'#10'end;'#10#10'end.');
    // without this the shared directory is OUTSIDE ownRoots and lint-all reports nothing on it
    S.Fx.Put('a\_D-RAG\drag-lint-project.json', '{ "ownRoots": [".", "../shared"] }');
    S.Fx.Put('b\_D-RAG\drag-lint-project.json', '{ "ownRoots": [".", "../shared"] }');
    S.DbA:= S.Fx.P('a\_D-RAG\A.sqlite');
    S.DbB:= S.Fx.P('b\_D-RAG\B.sqlite');
    Reindex(S, S.DbA, [S.Sh, S.Fx.P('a')]);
    Reindex(S, S.DbB, [S.Sh, S.Fx.P('b')]);
    FRec.Add('fixture indexed', TFile.Exists(S.DbA) and TFile.Exists(S.DbB));

    // ---------------------------------------------------------------- convergence --
    for var U: string in ['Marked', 'Plain', 'MarkQ', 'MarkDel', 'MarkInt', 'Busy', 'MarkTrunc', 'MarkType', 'MarkFix'] do
      DocApply(S, S.DbA, U);
    ReindexBoth(S);
    FRec.Add('A wrote a caller list naming its own unit', C4Rx(BlockLine(S, 'Marked', 'Called from'), 'AOnly'), 'block says: ' + BlockLine(S, 'Marked', 'Called from'));
    // B has a REAL new caller to record: this must stay drift
    FRec.Add('a genuinely new caller is still drift', DriftCount(S, S.DbB, 'Marked') > 0, 'B compiles BOnly, which A cannot see; that is not forgivable, it is work to do');
    // B documents: the merge must PRESERVE A's entry rather than replace it
    DocApply(S, S.DbB, 'Marked');
    ReindexBoth(S);
    var Merged: string:= BlockLine(S, 'Marked', 'Called from');
    FRec.Add('the merged block keeps the other project''s caller', C4Rx(Merged, 'AOnly'), 'block says: ' + Merged);
    FRec.Add('the merged block gains this project''s caller', C4Rx(Merged, 'BOnly'), 'block says: ' + Merged);
    FRec.Add('B sees no drift on the merged block', DriftCount(S, S.DbB, 'Marked') = 0, 'the assertion that would have caught all four incidents on this seam');
    // PROJECT TAGS: B's write is in the TAGGED form, A's untagged legacy entry must be ADOPTED once by A
    FRec.Add('A sees its one-time ADOPTION as drift', DriftCount(S, S.DbA, 'Marked') > 0, 'the line entered the tagged regime under B; A has not tagged its entry yet');
    DocApply(S, S.DbA, 'Marked');
    ReindexBoth(S);
    var Adopted: string:= BlockLine(S, 'Marked', 'Called from');
    FRec.Add('the adoption only TAGS: both callers kept, each under its own project', TRegEx.IsMatch(Adopted, '\[A\]AOnly\.CallFromA', [roIgnoreCase]) and TRegEx.IsMatch(Adopted, '\[B\]BOnly\.CallFromB', [roIgnoreCase]), 'block says: ' + Adopted);
    FRec.Add('B still sees no drift after A''s adoption', DriftCount(S, S.DbB, 'Marked') = 0, 'A''s write must not provoke B');
    FRec.Add('A sees no drift on the merged block', DriftCount(S, S.DbA, 'Marked') = 0, 'A must not call the union stale just because it cannot see BOnly');
    FRec.Add('idempotent under A: no second edit', DocEditCount(S, S.DbA, 'Marked') = 0);
    FRec.Add('idempotent under B: no second edit', DocEditCount(S, S.DbB, 'Marked') = 0);

    // ------------------------------------------------------------------- controls --
    FRec.Add('an UNMARKED shared unit keeps old behaviour', DriftCount(S, S.DbB, 'Plain') > 0, 'the marker is what opts in -- nothing changes for anyone who has not marked');
    // a '?' entry is KNOWN uncertain, so it is never forgiven
    WriteShared(S, 'MarkQ', TRegEx.Replace(ReadStripped(S, 'MarkQ'), '(///\s*Called from:.*?)(\r?\n)', '$1, Ghost.Caller (Ghost.pas) ?$2', [roMultiLine, roIgnoreCase]));
    Reindex(S, S.DbA, [S.Sh]);
    FRec.Add('a ? entry is still drift', DriftCount(S, S.DbA, 'MarkQ') > 0, 'uncertainty-derived entries must still be cleaned');
    // an entry naming a unit that IS in this closure cannot be excused
    WriteShared(S, 'MarkDel', TRegEx.Replace(ReadStripped(S, 'MarkDel'), '(///\s*Called from:.*?)(\r?\n)', '$1, AOnly.NoSuchProc (AOnly.pas)$2', [roMultiLine, roIgnoreCase]));
    Reindex(S, S.DbA, [S.Sh]);
    FRec.Add('an in-closure deletion is still drift', DriftCount(S, S.DbA, 'MarkDel') > 0);
    // intrinsic facts keep byte-compare semantics
    WriteShared(S, 'MarkInt', TRegEx.Replace(ReadStripped(S, 'MarkInt'), '(///\s*Called from:.*?\r?\n)', '$1/// Calls: NoSuchCallee'#13#10, [roMultiLine, roIgnoreCase]));
    Reindex(S, S.DbA, [S.Sh]);
    FRec.Add('intrinsic drift is unaffected', DriftCount(S, S.DbA, 'MarkInt') > 0);

    // A MARKED UNIT'S INBOUND LISTS ARE NEVER TRUNCATED
    var Busy: string:= BlockLine(S, 'Busy', 'Called from');
    FRec.Add('a marked unit''s inbound list is not truncated', not C4Rx(Busy, '\(\+\d+ more\)'), 'block says: ' + Busy);
    FRec.Add('all 7 callers are shown, not the cap''s 5', C4Cnt(Busy, '(?i)BusyCaller\d') = BUSY_CALLERS, 'block says: ' + Busy);
    FRec.Add('the uncapped block is stable under A', DriftCount(S, S.DbA, 'Busy') = 0, 'a 7-entry line must be as idempotent as a 5-entry one');
    FRec.Add('no second edit under A on the uncapped block', DocEditCount(S, S.DbA, 'Busy') = 0);
    // THE EMPTY-RENDER CASE: B compiles Busy and never calls BusyRoutine, so B's fresh render is EMPTY
    FRec.Add('the empty-render block is not deleted under B', DocEditCount(S, S.DbB, 'Busy') = 0, 'B renders nothing; every stored entry names AOnly, which B cannot see');
    FRec.Add('and B reports no drift on it', DriftCount(S, S.DbB, 'Busy') = 0, 'the checker half -- it used to decide on the residual compare');
    FRec.Add('A still sees no drift on the same block', DriftCount(S, S.DbA, 'Busy') = 0, 'the wide project must not be provoked into rewriting it either');
    // the SECOND capped inbound site (DocDisplayCount)
    var Ut: string:= BlockLine(S, 'MarkType', 'Used in units');
    FRec.Add('the Used-in-units fixture clears the cap', C4Cnt(Ut, '(?i)AUser\d\d') = TYPE_USERS, 'block says: ' + Ut);
    FRec.Add('Used in units: is not truncated on a marked unit', not C4Rx(Ut, '\(\+\d+ more\)'), 'block says: ' + Ut);
    // the truncation guard is STILL LIVE: a '(+N more)' in the STORED line is never forgiven
    WriteShared(S, 'MarkTrunc', TRegEx.Replace(ReadStripped(S, 'MarkTrunc'), '(///\s*Called from:.*?)(\r?\n)', '$1 (+3 more)$2', [roMultiLine, roIgnoreCase]));
    ReindexBoth(S);
    FRec.Add('a truncated STORED line is still not forgiven', DriftCount(S, S.DbB, 'MarkTrunc') > 0, 'a window onto the list is not the list; today''s byte compare stands');

    // ------------------------------------------------- the OTHER writer entry point --
    var TokText: string:= ReadStripped(S, 'Marked');
    FRec.Add('no marker text leaked into a fact line', not TRegEx.IsMatch(TokText, '^\s*///\s*(Called from|Used by|Used in units):.*drag-lint:auto', [roMultiLine, roIgnoreCase]),
      'the stored-side parse must stop at AUTO_END, not at the next label');
    FRec.Add('exactly one END marker in the block', C4Occ(TokText, 'drag-lint:auto END') = 1, 'found ' + IntToStr(C4Occ(TokText, 'drag-lint:auto END')));
    var Ln: string:= BlockLine(S, 'Marked', 'Called from');
    var Entries: TArray<string>:= nil;
    for var E: string in TRegEx.Replace(Ln, '.*Called from:', '', [roIgnoreCase]).Split([',']) do
      if Trim(E) <> '' then
        Entries:= Entries + [Trim(E)];
    var Uniq: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
    try
      for var E: string in Entries do
        Uniq.AddOrSetValue(E, True);
      FRec.Add('no entry is duplicated in the merged list', Uniq.Count = Length(Entries), 'list: ' + Ln);
    finally
      Uniq.Free;
    end;
    FRec.Add('the --fix path starts from real drift', DriftCount(S, S.DbB, 'MarkFix') > 0);
    // lint-all --fix --apply on a loose dir index opts out of the compile gate (1.52 BK-GATE B23)
    FixAll(S, S.DbB);
    var Fixed: string:= BlockLine(S, 'MarkFix', 'Called from');
    FRec.Add('--fix keeps the other project''s caller', C4Rx(Fixed, 'AOnly'), 'block says: ' + Fixed);
    FRec.Add('--fix gains this project''s caller', C4Rx(Fixed, 'BOnly'), 'block says: ' + Fixed);
    FRec.Add('--fix converges under B', DriftCount(S, S.DbB, 'MarkFix') = 0);
    // A's one-time adoption through the --fix path: it must be offered as fixable, and once applied BOTH converge
    FixAll(S, S.DbA);
    FRec.Add('--fix converges under A too', DriftCount(S, S.DbA, 'MarkFix') = 0, 'the repairer must not write what the checker then calls stale -- incident five');
    FRec.Add('--fix: A''s adoption does not provoke B', DriftCount(S, S.DbB, 'MarkFix') = 0);
  finally
    S.Fx.Free;
  end;
end;

procedure TDLT3s7SharedUnitStalenessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s7SharedUnitStalenessTest.T1StalenessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1StalenessCheck', [
    'fixture indexed', 'A wrote a caller list naming its own unit', 'a genuinely new caller is still drift', 'the merged block keeps the other project''s caller',
    'the merged block gains this project''s caller', 'B sees no drift on the merged block', 'A sees its one-time ADOPTION as drift',
    'the adoption only TAGS: both callers kept, each under its own project', 'B still sees no drift after A''s adoption', 'A sees no drift on the merged block',
    'idempotent under A: no second edit', 'idempotent under B: no second edit', 'an UNMARKED shared unit keeps old behaviour', 'a ? entry is still drift',
    'an in-closure deletion is still drift', 'intrinsic drift is unaffected', 'a marked unit''s inbound list is not truncated', 'all 7 callers are shown, not the cap''s 5',
    'the uncapped block is stable under A', 'no second edit under A on the uncapped block', 'the empty-render block is not deleted under B', 'and B reports no drift on it',
    'A still sees no drift on the same block', 'the Used-in-units fixture clears the cap', 'Used in units: is not truncated on a marked unit',
    'a truncated STORED line is still not forgiven', 'no marker text leaked into a fact line', 'exactly one END marker in the block',
    'no entry is duplicated in the merged list', 'the --fix path starts from real drift', '--fix keeps the other project''s caller', '--fix gains this project''s caller',
    '--fix converges under B', '--fix converges under A too', '--fix: A''s adoption does not provoke B']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s7SharedUnitStalenessTest);

end.
