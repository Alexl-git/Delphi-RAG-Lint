unit DLT.T4e7.DiaglistHarness;

/// <summary>Twin of run_diaglist_harness.ps1: DragLint.Plugin.DiagList's panel order, nearest row, clipboard text, Fix-all
/// enablement, content signature, autofix summary, uses-fix text and the multi-project rename preview parser, through the
/// DiagListHarness.dpr console harness.</summary>
/// <remarks>FIXDCC: the harness is built by TT4e7.HarnessBuild (gated dcc64, -U src\delphi-plugin) into a TT4e7Fx scratch folder.
/// The key=value output is read the runner's way (strict '^key=value$', value as is, keys case-insensitive, -eq ignores
/// case). The runner has no SKIP. Build + DONE + 111 key checks: 113 checks -> 113 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_diaglist_harness.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7DiaglistHarnessTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the harness once, runs it and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7DiaglistHarnessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

type
  /// <summary>One `$kv[key] -eq want` check of the runner; Key2/Want2 set = both must hold.</summary>
  TKvCheck = record
    Id, Key, Want, Key2, Want2: string;
  end;

const
  TAIL_LINES = 4;
  C_BUILD = 'DiagListHarness.dpr builds (Win64 Debug)';
  C_DONE = 'harness ran to completion';
  C_C3 = 'C3 first row after header is line 10';
  KV: array[0..97] of TKvCheck = (
    (Id: 'O1 order is by (line, col, index), not the rule-grouped input order'; Key: 'order'; Want: '1,4,3,2,0'),
    (Id: 'O2 lines read top-to-bottom'; Key: 'lines'; Want: '10,10,11,227,227'),
    (Id: 'N1 exact line -> first row on it'; Key: 'near.exact10'; Want: '0'),
    (Id: 'N2 exact line 11 -> its row'; Key: 'near.exact11'; Want: '2'),
    (Id: 'N3 caret above every finding -> first'; Key: 'near.before'; Want: '0'),
    (Id: 'N4 caret below every finding -> first row of the last line'; Key: 'near.after'; Want: '3'),
    (Id: 'N5 caret in a gap -> nearer row (11 beats 227 from 100)'; Key: 'near.mid'; Want: '2'),
    (Id: 'N6 equal distance -> the row ABOVE'; Key: 'near.tie'; Want: '0'),
    (Id: 'N7 no rows -> -1'; Key: 'near.empty'; Want: '-1'),
    (Id: 'N8 non-positive line -> -1'; Key: 'near.zero'; Want: '-1'),
    (Id: 'C1 one row format'; Key: 'line0'; Want: '[W] (10:5) uu ShellAPI  [unused-unit-in-uses]'),
    (Id: 'C2 header + 5 rows'; Key: 'text.lines'; Want: '6'),
    (Id: 'C4 last row is the last line'; Key: 'text.last'; Want: '[I] (227:7) pf A  [public-field]'),
    (Id: 'C5 ends in CRLF'; Key: 'text.crlfend'; Want: 'TRUE'),
    (Id: 'C6 a selection copies only its rows, no header when none given'; Key: 'text.sel';
      Want: '[W] (11:5) uu ShlObj  [unused-unit-in-uses]'),
    (Id: 'C7 nothing emitted -> empty text (no lone header)'; Key: 'text.none'; Want: '[]'),
    (Id: 'F1 two fixable findings counted (rule-id compared case-insensitively)'; Key: 'fix.two'; Want: '2'),
    (Id: 'F2 no fixable rule -> 0 (item disabled)'; Key: 'fix.no'; Want: '0'),
    (Id: 'F3 no findings -> 0'; Key: 'fix.empty'; Want: '0'),
    (Id: 'S1 equal sets -> equal signature'; Key: 'sig.same'; Want: 'TRUE'),
    (Id: 'S2 same COUNT, changed message -> differs'; Key: 'sig.msg'; Want: 'TRUE'),
    (Id: 'S3 same COUNT, changed line -> differs'; Key: 'sig.line'; Want: 'TRUE'),
    (Id: 'S4 empty vs non-empty -> differs'; Key: 'sig.emptydiff'; Want: 'TRUE'),
    (Id: 'A1 applied line extracted'; Key: 'af.applied'; Want: 'applied 2 edit(s) across 1 file(s) (.bak written)'),
    (Id: 'A2 nothing-fixable line extracted'; Key: 'af.none'; Want: 'no fixable findings (of 14 finding(s))'),
    (Id: 'A3 no summary -> empty'; Key: 'af.missing'; Want: '[]'),
    (Id: 'A4 applied N>0 -> True'; Key: 'af.isapplied'; Want: 'TRUE'),
    (Id: 'A5 applied 0 -> False'; Key: 'af.zero'; Want: 'FALSE'),
    (Id: 'A6 nothing fixable -> False'; Key: 'af.noneapplied'; Want: 'FALSE'),
    (Id: 'A7 a summary split INTO a stderr note is still found (the IDE reported nothing, 2026-10-13)'; Key: 'af.interleaved';
      Want: 'no fixable findings (of 147 finding(s))'),
    (Id: 'A8 the not-opted-in naming rules are read from the engine note'; Key: 'af.optout';
      Want: 'const-casing, type-name-prefix'),
    (Id: 'A9 ... and no note means none'; Key: 'af.nooptout'; Want: '[]'),
    (Id: 'U1 the unit name is read from the finding'; Key: 'uu.name'; Want: 'System.Win.Registry'),
    (Id: 'U2 another rule''s message yields no unit'; Key: 'uu.other'; Want: '[]'),
    (Id: 'U3 a verified remove is reported as applied (unit compared case-insensitively)'; Key: 'uf.remove';
      Want: 'applied 1 edit(s): system.win.registry removed (.bak written)'),
    (Id: 'U4 a verified move says where it went'; Key: 'uf.move';
      Want: 'applied 1 edit(s): System.IniFiles moved to the implementation section (.bak written)'),
    (Id: 'U5 a skipped unit says why, and is not applied'; Key: 'uf.skip';
      Want: 'no change: System.SysUtils -- moving it did not verify'),
    (Id: 'U6 a unit not in the document is a no-change'; Key: 'uf.absent';
      Want: 'no change: Vcl.Nothing -- not in this unit''s uses clause'),
    (Id: 'U7 no JSON at all -> empty (caller reports the failure)'; Key: 'uf.nojson'; Want: '[]'),
    (Id: 'U8 the shared completion path sees a move as applied'; Key: 'uf.applied'; Want: 'TRUE'),
    (Id: 'U9 ... and a skip as not applied'; Key: 'uf.notapplied'; Want: 'FALSE'),
    (Id: 'R1 owners read from rename-owners'; Key: 'rp.owners'; Want: '4'),
    (Id: 'R2 probed read from "of N indexes"'; Key: 'rp.probed'; Want: '37'),
    (Id: 'R3 four project lines (2 rename-project + 2 named only in the apply counts)'; Key: 'rp.projects'; Want: '4'),
    (Id: 'R4 project line shape'; Key: 'rp.project0'; Want: 'Micronite2027 -- index fresh, 0 reference(s)'),
    (Id: 'R5 reindexed state carried'; Key: 'rp.project1'; Want: 'MicroniteMW1Service -- index reindexed, 0 reference(s)'),
    (Id: 'R6 a project only in the counts says its index state was not reported'; Key: 'rp.project2';
      Want: 'DMTEST -- index not reported, 0 reference(s)'),
    (Id: 'R7 no refusal in a plain preview'; Key: 'rp.refused'; Want: '[]'),
    (Id: 'R8 old/new from the first applied target'; Key: 'rp.old'; Want: 'LotNotes_Headline'; Key2: 'rp.new';
      Want2: 'LotNotesHeadline'),
    (Id: 'R9 one applied rename'; Key: 'rp.renames'; Want: '1'),
    (Id: 'R10 dropped target with its reason'; Key: 'rp.dropped0';
      Want: 'L40 Foo_Bar -> FooBar: project MicroniteMW1Service: name FooBar already declared in uX'),
    (Id: 'R11 rename-unknown kept as text'; Key: 'rp.unknown0'; Want: 'C:\x\X.sqlite: database disk image is malformed'), // dl:ok hardcoded-absolute-path@aca4 -- REVIEWED 2026-12-06 DTEST4E t4e7: expected harness TEXT, never opened
    (Id: 'R12 4 owners -> confirm first (criterion 16)'; Key: 'rp.action'; Want: '1'),
    (Id: 'R13 confirmation says only indexed projects were checked (criterion 19)'; Key: 'rc.notindexed'; Want: 'TRUE'),
    (Id: 'R14 confirmation names every owning project'; Key: 'rc.allnames'; Want: 'TRUE'),
    (Id: 'R15 confirmation names the rename and the unit'; Key: 'rc.header'; Want: 'TRUE'),
    (Id: 'R16 confirmation lists the dropped target'; Key: 'rc.dropped'; Want: 'TRUE'),
    (Id: 'R17 confirmation lists the unknown index'; Key: 'rc.unknown'; Want: 'TRUE'),
    (Id: 'R18 confirmation gives owners and indexes checked'; Key: 'rc.counts'; Want: 'TRUE'),
    (Id: 'R19 refusal text after "rename refused -- "'; Key: 'rr.refused';
      Want: 'project MicroniteMW1Service: name MyConst already declared in uB'),
    (Id: 'R20 a refusal -> refuse, nothing applied (criterion 18)'; Key: 'rr.action'; Want: '2'),
    (Id: 'R21 single-project output -> owners=0'; Key: 'rs.owners'; Want: '0'),
    (Id: 'R22 ... no project lines'; Key: 'rs.projects'; Want: '0'),
    (Id: 'R23 ... apply at once, as before'; Key: 'rs.action'; Want: '0'),
    (Id: 'R24 a tag split into a stderr note is still read'; Key: 'rx.owners'; Want: '3'; Key2: 'rx.probed'; Want2: '5'),
    (Id: 'R25 references summed over every applied target'; Key: 'rx.project0'; Want: 'A -- index fresh, 3 reference(s)'),
    (Id: 'R26 a rename-project reason suffix is kept'; Key: 'rx.project1';
      Want: 'B -- index unverified (reindex failed: exit 2), 2 reference(s)'),
    (Id: 'R27 a library owner line'; Key: 'rx.project2'; Want: 'LIB -- index library, 0 reference(s)'),
    (Id: 'R28 every applied rename listed'; Key: 'rx.renames'; Want: 'My_Const -> MyConst|Other_Const -> OtherConst'),
    (Id: 'R29 ... and the confirmation lists both'; Key: 'rx.multi'; Want: 'TRUE'),
    (Id: 'R30 3 owners -> confirm'; Key: 'rx.action'; Want: '1'),
    (Id: 'R31 "0 of 0" (manifest did not load) read'; Key: 'rm.owners'; Want: '0'),
    (Id: 'R32 free-text rename-unknown kept whole'; Key: 'rm.unknown0';
      Want: 'manifest did not load completely: C:\x\drag-lint.json: Unexpected character'),
    (Id: 'R33 0 owners + refusal -> refuse, NOT apply'; Key: 'rm.action'; Want: '2'),
    (Id: 'R34 0 owners + unknown, no refusal (batch) -> confirm, NOT apply'; Key: 'rb.action'; Want: '1'),
    (Id: 'R35 apply run: the refusal is the Diagnostics summary (last autofix: line)'; Key: 'ra.summary';
      Want: 'rename refused -- project B: uB.pas:7 changed since it was indexed'),
    (Id: 'R36 ... which by itself reads as not applied'; Key: 'ra.summaryapplied'; Want: 'FALSE'),
    (Id: 'R37 ... but the earlier applied line is seen, so the buffer is reloaded'; Key: 'ra.anyapplied'; Want: 'TRUE'),
    (Id: 'R38 rename-dropped-at-write is parsed'; Key: 'ra.dropped0'; Want: 'My_Const -> MyConst C:\w\B\uB.pas:7 (stale)'),
    (Id: 'R39 applied 0 -> nothing to reload'; Key: 'ra.noneapplied'; Want: 'FALSE'),
    (Id: 'R40 80 applied renames parsed'; Key: 'cap.renames'; Want: '80'),
    (Id: 'R41 the confirmation lists the first 10 renames'; Key: 'cap.tenth'; Want: 'TRUE'; Key2: 'cap.eleventh';
      Want2: 'FALSE'),
    (Id: 'R42 ... then "... and 70 more"'; Key: 'cap.more'; Want: 'TRUE'),
    (Id: 'R43 dropped list capped the same way (10 + "... and 5 more")'; Key: 'cap.dropmore'; Want: 'TRUE'),
    (Id: 'R44 project lines stay complete'; Key: 'cap.projects'; Want: 'TRUE'),
    (Id: 'R45 rename-local: N read'; Key: 'rl.count'; Want: '3'),
    (Id: 'R46 single-project renames -> confirm (local) before applying'; Key: 'rl.action'; Want: '3'),
    (Id: 'R47 local confirmation text'; Key: 'rl.text'; Want: 'Rename 3 identifier(s) in Micronite2027?'),
    (Id: 'R48 rename-local: 0 -> apply as before'; Key: 'rl.zero'; Want: '0'),
    (Id: 'R49 2 owners with rename-local: 0 -> the multi-project confirm'; Key: 'rl.multi'; Want: '1'),
    (Id: 'R50 index=stale owners counted once per project (Ruling 12)'; Key: 'st.stale'; Want: '1'),
    (Id: 'R51 rename-unindexed read, one entry per section (Ruling 14)'; Key: 'st.unindexed'; Want: 'DMTEST (C:\x\DMTEST.sqlite)'),
    (Id: 'R52 a stale project line keeps its changed-file count'; Key: 'st.project1';
      Want: 'B -- index stale (2 changed file(s)), 1 reference(s)'),
    (Id: 'R53 confirmation warns that stale indexes are reindexed before writing'; Key: 'st.staletext'; Want: 'TRUE'),
    (Id: 'R54 confirmation names the configured project that has no index'; Key: 'st.unindexedtext'; Want: 'TRUE'),
    (Id: 'R55 no stale owner -> no reindex warning'; Key: 'st.nostale'; Want: 'FALSE'),
    (Id: 'R56 rename-unindexed turns a single-project fix into a confirm (owner 2026-10-14)'; Key: 'st.singleaction'; Want: '1'),
    (Id: 'R57 single-owner confirm names every unindexed section'; Key: 'un.text'; Want: 'TRUE'));
  KV2: array[0..11] of TKvCheck = (
    (Id: 'R58 single-owner confirm does not claim 0 owners / 0 renames'; Key: 'un.noowners'; Want: 'FALSE'),
    (Id: 'R59 no rename-unindexed -> single-owner fix applies as before'; Key: 'un.plain'; Want: '0'),
    (Id: 'R60 refusal + rename-unindexed -> refuse'; Key: 'un.refuse'; Want: '2'),
    (Id: 'R61 Fix all (rename-local) + rename-unindexed -> the unindexed confirm'; Key: 'un.local'; Want: '1'),
    (Id: 'R62 unindexed section list capped at 10'; Key: 'un.cap'; Want: 'TRUE'),
    (Id: 'R63 a tag-mismatch owner keeps its unverified reason verbatim'; Key: 'tm.project1';
      Want: 'C -- index unverified (index was built from project A, not C.dproj -- rebuild it: drag-lint index --project ' +
      'C:\w\C\C.dproj --db C:\w\C.sqlite --rebuild), 0 reference(s)'), // dl:ok hardcoded-absolute-path@e797 -- REVIEWED 2026-12-06 DTEST4E t4e7: expected harness TEXT, never opened
    (Id: 'R64 a missing-member owner keeps its stale reason verbatim'; Key: 'tm.project2';
      Want: 'E -- index stale (1 project member(s) not in the index: C:\w\E\uLate.pas), 0 reference(s)'),
    (Id: 'R65 ... and counts as stale (unverified does not)'; Key: 'tm.stale'; Want: '1'),
    (Id: 'R66 ... and the refusal wins -> refuse'; Key: 'tm.action'; Want: '2'),
    (Id: 'R67 one stale owner adds one reindex budget to the apply timeout'; Key: 'ta.stale1'; Want: '660000'),
    (Id: 'R68 no deadline stays no deadline'; Key: 'ta.nodeadline'; Want: '0'),
    (Id: 'R69 no stale owner -> the fix''s own timeout'; Key: 'ta.fresh'; Want: '60000'));

/// <summary>All key checks in the runner's order, C3 placed after C2.</summary>
function Checks: TArray<TKvCheck>;
begin
  Result:= nil;
  for var C: TKvCheck in KV do
    Result:= Result + [C];
  for var C: TKvCheck in KV2 do
    Result:= Result + [C];
end;

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_DONE];
  for var C: TKvCheck in Checks do
  begin
    Result:= Result + [C.Id];
    if C.Key = 'text.lines' then
      Result:= Result + [C_C3];
  end;
end;

procedure TDLT4e7DiaglistHarnessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7diaglist');
  try
    try
      var OutDir: string:= Fx.P('out');
      var B: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\autotest\fixtures\diaglist'), 'DiagListHarness.dpr',
        '-U"' + TDLPaths.Repo('src\delphi-plugin') + '"', OutDir);  // dl:ok duplicate-code@faa2 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
      var BuildOk: Boolean:= TT4e7.BuildOk(B);
      FRec.Add(C_BUILD, BuildOk, TT4e7.Tail(B.StdOut, TAIL_LINES));
      var Exe: string:= TPath.Combine(OutDir, 'DiagListHarness.exe');
      if not BuildOk or not TFile.Exists(Exe) then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'the runner exits 1 when the harness does not build');
        Exit;
      end;
      var Out: string:= TDLProcess.Run(Exe, [], OutDir).Both;
      var Kv: TDictionary<string, string>:= TT4e7.KeyValues(Out, False);
      try
        FRec.Add(C_DONE, C4Rx(Out, '(?m)^DONE'));
        for var C: TKvCheck in Checks do
        begin
          var Got: string;
          var Ok: Boolean:= Kv.TryGetValue(C.Key, Got) and SameText(Got, C.Want);
          var Got2: string:= '';
          if C.Key2 <> '' then
            Ok:= Ok and Kv.TryGetValue(C.Key2, Got2) and SameText(Got2, C.Want2);
          FRec.Add(C.Id, Ok, 'got: ' + Got + (if C.Key2 <> '' then ' / ' + Got2 else ''));
          if C.Key = 'text.lines' then
          begin
            var First, Line0: string;
            var HasFirst: Boolean:= Kv.TryGetValue('text.first', First);
            var HasLine0: Boolean:= Kv.TryGetValue('line0', Line0);
            FRec.Add(C_C3, (HasFirst = HasLine0) and SameText(First, Line0), 'got: ' + First);
          end;
        end;
      finally
        Kv.Free;
      end;
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7DiaglistHarnessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7DiaglistHarnessTest.TT4e7DiaglistHarnessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7DiaglistHarnessCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7DiaglistHarnessTest);

end.
