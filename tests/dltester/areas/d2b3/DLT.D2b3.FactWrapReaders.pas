unit DLT.D2b3.FactWrapReaders;

/// <summary>Every reader of a stored managed block reads a fact list the writer split over several /// lines (run_doc_fact_wrap_readers.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_fact_wrap_readers.ps1 (arms F1 merge, F2 forget, F3 CRLF, F4 wrapped fresh render, F5 legacy line; 49 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Identifies one recorded check of the fixture.</summary>
  TChkId = (ckSetupIndexed,
    ckSetupTargetSpansThreeLines,
    ckSetupWithinLimit,
    ckF1DocumentRan,
    ckF1TargetNoDuplicates,
    ckF1TargetMergedA3,
    ckF1TargetKeepsZ1,
    ckF1TargetKeepsZ2,
    ckF1TargetKeepsZ3,
    ckF1TargetSharedTags,
    ckF1TargetEightEntries,
    ckF1Target2NoDuplicates,
    ckF1Target2Keeps40,
    ckF1Target2MergedA1,
    ckF1Target2Wrapped,
    ckF1Target2CoveredByAfterList,
    ckF1Target2ParaBalanced,
    ckF1Target3Keeps40Once,
    ckF1Target3RenderedFacts,
    ckF1Target3Wrapped,
    ckF1LinesWithinLimit,
    ckF3NoBareLfAfterMerge,
    ckF1SecondRunNoOp,
    ckF2ListTagsProjB,
    ckF2ListTagsProjA,
    ckF2ForgetRan,
    ckF2CountsIncludeContinuation,
    ckF2NoProjBLeft,
    ckF2TargetZGone,
    ckF2TargetSharedBecameA,
    ckF2TargetKeepsA,
    ckF2Target2DroppedWhole,
    ckF2Target2FenceIntact,
    ckF3NoBareLfAfterForget,
    ckF4DocumentRan,
    ckF4Entries180,
    ckF4NoDuplicates,
    ckF4AllProjATagged,
    ckF4Keeps30ProjB,
    ckF4Wrapped,
    ckF4LinesWithinLimit,
    ckF4SecondRunNoOp,
    ckF5ForgetRan,
    ckF5StaysOneLine,
    ckF5StillLegacy,
    ckF5ProjCGone,
    ckF5TagsKept,
    ckF5ControlOverLong,
    ckF3NoBareLfAfterLegacy);

  /// <summary>Wrapped stored fact lists through document --apply and doc-forget.</summary>
  [TestFixture]  // dl:ok high-response@2fab -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('d2b3')]
  TDLD2b3FactWrapReadersTest = class
  strict private
    FWork: string;
    FFlags: array[TChkId] of Boolean;
    FMsgs: array[TChkId] of string;
    procedure Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
    procedure Pass(pIdx: TChkId);
  public
    /// <summary>Runs every arm once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: ProjA indexed.</summary>
    [Test] procedure SetupIndexed;
    /// <summary>setup: the stored Target list spans 3 physical lines.</summary>
    [Test] procedure SetupTargetSpansThreeLines;
    /// <summary>setup: every stored line is within the limit.</summary>
    [Test] procedure SetupWithinLimit;
    /// <summary>F1: document --apply ran.</summary>
    [Test] procedure F1DocumentRan;
    /// <summary>F1: Target no entry is duplicated.</summary>
    [Test] procedure F1TargetNoDuplicates;
    /// <summary>F1: Target ProjA's missing caller was merged in.</summary>
    [Test] procedure F1TargetMergedA3;
    /// <summary>F1: Target ProjB-only uZ.Z1 from a continuation line survives.</summary>
    [Test] procedure F1TargetKeepsZ1;
    /// <summary>F1: Target ProjB-only uZ.Z2 survives.</summary>
    [Test] procedure F1TargetKeepsZ2;
    /// <summary>F1: Target ProjB-only uZ.Z3 survives.</summary>
    [Test] procedure F1TargetKeepsZ3;
    /// <summary>F1: Target the shared entry keeps both tags.</summary>
    [Test] procedure F1TargetSharedTags;
    /// <summary>F1: Target exactly eight entries.</summary>
    [Test] procedure F1TargetEightEntries;
    /// <summary>F1: Target2 no entry is duplicated.</summary>
    [Test] procedure F1Target2NoDuplicates;
    /// <summary>F1: Target2 all 40 ProjB-only entries survive.</summary>
    [Test] procedure F1Target2Keeps40;
    /// <summary>F1: Target2 ProjA's caller was merged in.</summary>
    [Test] procedure F1Target2MergedA1;
    /// <summary>F1: Target2 the merged list is written wrapped.</summary>
    [Test] procedure F1Target2Wrapped;
    /// <summary>F1: Target2 Covered by is re-inserted whole, after the whole Called from list.</summary>
    [Test] procedure F1Target2CoveredByAfterList;
    /// <summary>F1: Target2 every physical line is a /// line with no stray fact split.</summary>
    [Test] procedure F1Target2ParaBalanced;
    /// <summary>F1: Target3 the re-inserted list keeps all 40 entries, once each.</summary>
    [Test] procedure F1Target3Keeps40Once;
    /// <summary>F1: Target3 the rendered facts are there too.</summary>
    [Test] procedure F1Target3RenderedFacts;
    /// <summary>F1: Target3 the re-inserted list is written wrapped.</summary>
    [Test] procedure F1Target3Wrapped;
    /// <summary>F1: no line of Shared.pas exceeds 1000 characters.</summary>
    [Test] procedure F1LinesWithinLimit;
    /// <summary>F3: no bare LF after the merge.</summary>
    [Test] procedure F3NoBareLfAfterMerge;
    /// <summary>F1: a second document run is a no-op.</summary>
    [Test] procedure F1SecondRunNoOp;
    /// <summary>F2: --list-tags counts every ProjB tag, continuation lines included.</summary>
    [Test] procedure F2ListTagsProjB;
    /// <summary>F2: --list-tags counts every ProjA tag.</summary>
    [Test] procedure F2ListTagsProjA;
    /// <summary>F2: doc-forget ran.</summary>
    [Test] procedure F2ForgetRan;
    /// <summary>F2: the counts include the continuation lines.</summary>
    [Test] procedure F2CountsIncludeContinuation;
    /// <summary>F2: no ProjB tag remains anywhere.</summary>
    [Test] procedure F2NoProjBLeft;
    /// <summary>F2: Target the ProjB-only entries on the continuation lines are gone.</summary>
    [Test] procedure F2TargetZGone;
    /// <summary>F2: Target [ProjA,ProjB] became [ProjA].</summary>
    [Test] procedure F2TargetSharedBecameA;
    /// <summary>F2: Target ProjA entries kept.</summary>
    [Test] procedure F2TargetKeepsA;
    /// <summary>F2: Target2 the emptied fact is dropped whole.</summary>
    [Test] procedure F2Target2DroppedWhole;
    /// <summary>F2: Target2 its fence is intact.</summary>
    [Test] procedure F2Target2FenceIntact;
    /// <summary>F3: no bare LF after doc-forget.</summary>
    [Test] procedure F3NoBareLfAfterForget;
    /// <summary>F4: document --apply ran.</summary>
    [Test] procedure F4DocumentRan;
    /// <summary>F4: Target4 180 entries (150 ProjA + 30 ProjB).</summary>
    [Test] procedure F4Entries180;
    /// <summary>F4: Target4 no entry is duplicated (tags ignored).</summary>
    [Test] procedure F4NoDuplicates;
    /// <summary>F4: Target4 every ProjA caller is tagged [ProjA].</summary>
    [Test] procedure F4AllProjATagged;
    /// <summary>F4: Target4 all 30 ProjB-only entries survive.</summary>
    [Test] procedure F4Keeps30ProjB;
    /// <summary>F4: Target4 the merged list is written wrapped.</summary>
    [Test] procedure F4Wrapped;
    /// <summary>F4: no line of Wide.pas exceeds 1000 characters.</summary>
    [Test] procedure F4LinesWithinLimit;
    /// <summary>F4: a second document run is a no-op.</summary>
    [Test] procedure F4SecondRunNoOp;
    /// <summary>F5: doc-forget ran.</summary>
    [Test] procedure F5ForgetRan;
    /// <summary>F5: the legacy line stays ONE physical line.</summary>
    [Test] procedure F5StaysOneLine;
    /// <summary>F5: it is still a legacy line (no para added).</summary>
    [Test] procedure F5StillLegacy;
    /// <summary>F5: the ProjC entry is gone.</summary>
    [Test] procedure F5ProjCGone;
    /// <summary>F5: the ProjA and ProjB tags are kept.</summary>
    [Test] procedure F5TagsKept;
    /// <summary>F5: POSITIVE CONTROL the line really is over 1000 characters.</summary>
    [Test] procedure F5ControlOverLong;
    /// <summary>F3: no bare LF after the legacy forget.</summary>
    [Test] procedure F3NoBareLfAfterLegacy;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.D2b3.Util,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir;

const
  CMaxCols = 1000;
  CRemote = 40;
  CFar = 30;
  CWideCallers = 150;
  CLegacyB = 45;
  CChunk1To = 13;
  CChunk2From = 14;
  CChunk2To = 27;
  CChunk3From = 28;
  CTargetEntries = 8;
  CTargetLines = 3;
  CLf = 10;
  CCr = 13;
  CDecl2 = '/// <remarks>'#10'/// <!-- drag-lint:auto BEGIN -->'#10;
  CFenceEnd = '/// <!-- drag-lint:auto END -->'#10'/// </remarks>'#10;

procedure TDLD2b3FactWrapReadersTest.Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
begin
  FFlags[pIdx]:= pOk;
  FMsgs[pIdx]:= pMsg;
end;

procedure TDLD2b3FactWrapReadersTest.Pass(pIdx: TChkId);
begin
  Assert.IsTrue(FFlags[pIdx], FMsgs[pIdx]);
end;

function BlockLines(const pPath, pDeclPat: string): TArray<string>;
begin
  var B: string:= TD1.BlockAbove(TD1.Lines(TD1.Get(pPath)), pDeclPat);
  Result:= if B = '' then nil else B.Split([#10]);
end;

function Logical(const pBlock: TArray<string>): string;
begin
  var Parts: TArray<string>:= [];
  for var L: string in pBlock do Parts:= Parts + [TRegEx.Replace(L, '^\s*///\s?', '')];
  Result:= TRegEx.Replace(string.Join(' ', Parts), '\s+', ' ');
end;

function CalledFrom(const pLogical: string): string;
begin
  var M: TMatch:= TRegEx.Match(pLogical, 'Called from: (.*?)</para>');
  Result:= if M.Success then M.Groups[1].Value else '';
end;

function Entries(const pList: string): TArray<string>;
begin
  Result:= nil;
  var Depth: Integer:= 0;
  var Start: Integer:= 0;
  for var I: Integer:= 0 to pList.Length - 1 do
  begin
    var Ch: Char:= pList[I + 1];
    if Ch = '[' then Inc(Depth) else if Ch = ']' then Dec(Depth);
    if (Ch = ',') and (Depth = 0) then
    begin
      Result:= Result + [pList.Substring(Start, I - Start).Trim];
      Start:= I + 1;
    end;
  end;
  var Tail: string:= pList.Substring(Start).Trim;
  if Tail <> '' then Result:= Result + [Tail];
end;

function Contains(const pArr: TArray<string>; const pS: string): Boolean;
begin
  Result:= False;
  for var S: string in pArr do
    if S = pS then Exit(True);
end;

function CountStarting(const pArr: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var S: string in pArr do
    if S.StartsWith(pPrefix) then Inc(Result);
end;

function DupCount(const pArr: TArray<string>; pStripTag: Boolean): Integer;
begin
  Result:= 0;
  var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var S: string in pArr do
    begin
      var K: string:= S;
      if pStripTag then K:= TRegEx.Replace(S, '^\[[^\]]*\]', '');
      var N: Integer;
      if Seen.TryGetValue(K, N) then Seen[K]:= N + 1 else Seen.Add(K, 1);
    end;
    for var P: TPair<string, Integer> in Seen do
      if P.Value > 1 then Inc(Result);
  finally
    Seen.Free;
  end;
end;

function BareLfCount(const pPath: string): Integer;
begin
  Result:= 0;
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  for var I: Integer:= 0 to High(B) do
    if (B[I] = CLf) and ((I = 0) or (B[I - 1] <> CCr)) then Inc(Result);
end;

function MaxLineLen(const pPath: string): Integer;
begin
  Result:= 0;
  for var L: string in TD1.Lines(TD1.Get(pPath)) do
    if L.Length > Result then Result:= L.Length;
end;

function TagCount(const pText, pTag: string): Integer;
begin
  Result:= 0;
  for var M: TMatch in TRegEx.Matches(pText, '\[([^\]]*)\]') do
    for var T: string in M.Groups[1].Value.Split([',']) do
      if T.Trim = pTag then Inc(Result);
end;

function LastLine(const pText: string): string;
begin
  var L: TArray<string>:= pText.Trim.Split([#10]);
  Result:= L[High(L)];
end;

function Join(const pArr: TArray<string>; const pFrom, pTo: Integer): string;
begin
  var P: TArray<string>:= [];
  for var I: Integer:= pFrom to pTo do P:= P + [pArr[I]];
  Result:= string.Join(', ', P);
end;

procedure TDLD2b3FactWrapReadersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3factwrap');
  var ShDir: string:= FWork + '\shared';
  var ADir: string:= FWork + '\appA';
  var BDir: string:= FWork + '\appB';
  TDirectory.CreateDirectory(ShDir);
  TDirectory.CreateDirectory(ADir);
  TDirectory.CreateDirectory(BDir);
  var DbA: string:= FWork + '\ProjA.sqlite';
  var Shared: string:= ShDir + '\Shared.pas';
  var DprA: string:= ADir + '\ProjA.dpr';
  var Long: TArray<string>:= [];
  for var I: Integer:= 1 to CRemote do Long:= Long + [Format('[ProjB]uZ.RemoteCaller%.2d (uZ.pas)', [I])];
  var L1: string:= Join(Long, 0, CChunk1To) + ',';
  var L2: string:= Join(Long, CChunk2From, CChunk2To) + ',';
  var L3: string:= Join(Long, CChunk3From, CRemote - 1);
  TD1.Put(Shared, 'unit Shared;   // dl:shared ProjA, ProjB'#10'interface'#10 + CDecl2 +
    '/// <para>Called from: [ProjA]uA.A1 (uA.pas), [ProjA]uA.A2 (uA.pas),'#10 +
    '/// [ProjA,ProjB]uX.Foo (uX.pas), [ProjB]uZ.Z1 (uZ.pas),'#10 +
    '/// [ProjB]uZ.Z2 (uZ.pas), [ProjB]uZ.Z3 (uZ.pas)</para>'#10 + CFenceEnd + 'procedure Target;'#10 + CDecl2 +
    '/// <para>Called from: ' + L1 + #10'/// ' + L2 + #10'/// ' + L3 + '</para>'#10 +
    '/// <para>Covered by: [ProjB]TestShared.TTests.Target2_works (TestShared.pas)</para>'#10 + CFenceEnd + 'procedure Target2;'#10 + CDecl2 +
    '/// <para>Called from: ' + L1 + #10'/// ' + L2 + #10'/// ' + L3 + '</para>'#10 + CFenceEnd + 'procedure Target3;'#10 +
    'implementation'#10'procedure Target;'#10'begin'#10'end;'#10'procedure Target2;'#10'begin'#10'end;'#10'procedure Target3;'#10'begin'#10'  Target;'#10'end;'#10'end.'#10);
  var Original: TBytes:= TFile.ReadAllBytes(Shared);
  TD1.Put(ShDir + '\uX.pas', 'unit uX;'#10'interface'#10'procedure Foo;'#10'implementation'#10'uses Shared;'#10'procedure Foo; begin Target; end;'#10'end.');
  TD1.Put(ADir + '\uA.pas', 'unit uA;'#10'interface'#10'procedure A1;'#10'procedure A2;'#10'procedure A3;'#10'implementation'#10'uses Shared;'#10 +
    'procedure A1; begin Target; Target2; end;'#10'procedure A2; begin Target; end;'#10'procedure A3; begin Target; end;'#10'end.');
  TD1.Put(DprA, 'program ProjA;'#10'uses Shared in ''..\shared\Shared.pas'', uX in ''..\shared\uX.pas'', uA in ''uA.pas'','#10 +
    '  Wide in ''..\shared\Wide.pas'', uW in ''uW.pas'';'#10'begin'#10'end.');
  TD1.Put(BDir + '\uZ.pas', 'unit uZ;'#10'interface'#10'procedure Z1;'#10'procedure Z2;'#10'procedure Z3;'#10'implementation'#10'uses Shared;'#10 +
    'procedure Z1; begin Target; end;'#10'procedure Z2; begin Target; end;'#10'procedure Z3; begin Target; end;'#10'end.');
  TD1.Put(BDir + '\ProjB.dpr', 'program ProjB;'#10'uses Shared in ''..\shared\Shared.pas'', uX in ''..\shared\uX.pas'', uZ in ''uZ.pas'';'#10'begin'#10'end.');
  // F4: Target4 has 150 ProjA callers, so its FRESH render is wrapped
  var Wide: string:= ShDir + '\Wide.pas';
  var WStored: TArray<string>:= ['[ProjA]uW.W001 (uW.pas)', '[ProjA]uW.W002 (uW.pas)', '[ProjA]uW.W150 (uW.pas)'];
  for var I: Integer:= 1 to CFar do WStored:= WStored + [Format('[ProjB]uZ.Far%.2d (uZ.pas)', [I])];
  TD1.Put(Wide, 'unit Wide;   // dl:shared ProjA, ProjB'#10'interface'#10 + CDecl2 + '/// <para>Called from: ' + Join(WStored, 0, High(WStored)) + '</para>'#10 +
    CFenceEnd + 'procedure Target4;'#10'implementation'#10'procedure Target4;'#10'begin'#10'end;'#10'end.');
  var WDecls: string:= TD2b3.Rows('procedure W%.3d;'#10, CWideCallers);
  var WImpls: string:= TD2b3.Rows('procedure W%.3d; begin Target4; end;'#10, CWideCallers);
  TD1.Put(ADir + '\uW.pas', 'unit uW;'#10#10'interface'#10#10 + WDecls + #10'implementation'#10#10'uses Wide;'#10#10 + WImpls + #10'end.'#10);
  // F5: a LEGACY fact line -- no para -- over 1000 characters
  var Legacy: string:= FWork + '\Legacy.pas';
  var LE: TArray<string>:= ['[ProjA]uA.A1 (uA.pas)'];
  for var I: Integer:= 1 to CLegacyB do LE:= LE + [Format('[ProjB]uZ.RemoteCaller%.2d (uZ.pas)', [I])];
  LE:= LE + ['[ProjC]uC.C1 (uC.pas)'];
  TD1.Put(Legacy, 'unit Legacy;   // dl:shared ProjA, ProjB, ProjC'#10'interface'#10 + CDecl2 + '/// Called from: ' + Join(LE, 0, High(LE)) + #10 +
    CFenceEnd + 'procedure Old;'#10'implementation'#10'procedure Old;'#10'begin'#10'end;'#10'end.');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', DprA, '--db', DbA], FWork);
  Chk(ckSetupIndexed, (R.ExitCode = 0) and TFile.Exists(DbA), LastLine(R.StdOut + R.StdErr));
  var Cnt: Integer:= 0;
  for var L: string in BlockLines(Shared, '^procedure Target;') do
    if TD1.M(L, 'uZ\.|uA\.|uX\.') then Inc(Cnt);
  Chk(ckSetupTargetSpansThreeLines, Cnt = CTargetLines, Cnt.ToString);
  Chk(ckSetupWithinLimit, MaxLineLen(Shared) <= CMaxCols, 'max ' + MaxLineLen(Shared).ToString);
  // F1: merge
  var P: TDLProcResult;
  P:= TD1.Spawn(['document', '--unit', Shared, '--db', DbA, '--apply', '--no-backup'], FWork);
  Chk(ckF1DocumentRan, P.ExitCode = 0, LastLine(P.StdOut + P.StdErr));
  var Es: TArray<string>:= Entries(CalledFrom(Logical(BlockLines(Shared, '^procedure Target;'))));
  var Joined: string:= string.Join(' | ', Es);
  Chk(ckF1TargetNoDuplicates, DupCount(Es, False) = 0, Joined);
  Chk(ckF1TargetMergedA3, Contains(Es, '[ProjA]uA.A3 (uA.pas)'), Joined);
  Chk(ckF1TargetKeepsZ1, Contains(Es, '[ProjB]uZ.Z1 (uZ.pas)'), Joined);
  Chk(ckF1TargetKeepsZ2, Contains(Es, '[ProjB]uZ.Z2 (uZ.pas)'), Joined);
  Chk(ckF1TargetKeepsZ3, Contains(Es, '[ProjB]uZ.Z3 (uZ.pas)'), Joined);
  Chk(ckF1TargetSharedTags, Contains(Es, '[ProjA,ProjB]uX.Foo (uX.pas)'), Joined);
  Chk(ckF1TargetEightEntries, Length(Es) = CTargetEntries, Length(Es).ToString + ': ' + Joined);
  var Blk2: TArray<string>:= BlockLines(Shared, '^procedure Target2;');
  var Es2: TArray<string>:= Entries(CalledFrom(Logical(Blk2)));
  Chk(ckF1Target2NoDuplicates, DupCount(Es2, False) = 0, 'duplicates');
  Chk(ckF1Target2Keeps40, CountStarting(Es2, '[ProjB]uZ.RemoteCaller') = CRemote, Length(Es2).ToString + ' entries');
  Chk(ckF1Target2MergedA1, Contains(Es2, '[ProjA]uA.A1 (uA.pas)'), Join(Es2, 0, 2));
  Cnt:= 0;
  for var L: string in Blk2 do if TD1.M(L, 'RemoteCaller') then Inc(Cnt);
  Chk(ckF1Target2Wrapped, Cnt > 1, 'physical lines ' + Cnt.ToString);
  var Lg2: string:= Logical(Blk2);
  Chk(ckF1Target2CoveredByAfterList, TD1.M(Lg2, 'RemoteCaller40 \(uZ\.pas\)</para> <para>Covered by: \[ProjB\]TestShared\.TTests\.Target2_works \(TestShared\.pas\)</para>'), Lg2);
  var Op, Cl: Integer;
  Op:= 0;
  Cl:= 0;
  for var L: string in Blk2 do
  begin
    if TD1.M(L, '<para>') then Inc(Op);
    if TD1.M(L, '</para>') then Inc(Cl);
  end;
  Chk(ckF1Target2ParaBalanced, Op = Cl, Format('open %d close %d', [Op, Cl]));
  var Blk3: TArray<string>:= BlockLines(Shared, '^procedure Target3;');
  var Es3: TArray<string>:= Entries(CalledFrom(Logical(Blk3)));
  Chk(ckF1Target3Keeps40Once, (Length(Es3) = CRemote) and (DupCount(Es3, False) = 0), Length(Es3).ToString + ' entries');
  Chk(ckF1Target3RenderedFacts, TD1.M(Logical(Blk3), 'Calls: .*Target'), Logical(Blk3));
  Cnt:= 0;
  for var L: string in Blk3 do if TD1.M(L, 'RemoteCaller') then Inc(Cnt);
  Chk(ckF1Target3Wrapped, Cnt > 1, 'physical lines ' + Cnt.ToString);
  Chk(ckF1LinesWithinLimit, MaxLineLen(Shared) <= CMaxCols, 'max ' + MaxLineLen(Shared).ToString);
  Chk(ckF3NoBareLfAfterMerge, BareLfCount(Shared) = 0, 'bare LF ' + BareLfCount(Shared).ToString);
  TDLEngine.Run(['index', '--project', DprA, '--db', DbA], FWork);
  var H: string:= TD1.Md5(Shared);
  P:= TD1.Spawn(['document', '--unit', Shared, '--db', DbA, '--apply', '--no-backup'], FWork);
  Chk(ckF1SecondRunNoOp, H = TD1.Md5(Shared), LastLine(P.StdOut + P.StdErr));
  // F2: forget, on the ORIGINAL fixture
  TFile.WriteAllBytes(Shared, Original);
  var OrigText: string:= TD1.Get(Shared);
  var WantB: Integer:= TagCount(OrigText, 'ProjB');
  var WantA: Integer:= TagCount(OrigText, 'ProjA');
  var Lt: string:= TD1.Spawn(['doc-forget', '--scope', Shared, '--list-tags'], FWork).Both;
  Chk(ckF2ListTagsProjB, TRegEx.IsMatch(Lt, '(?m)^\s*' + WantB.ToString + '\s+ProjB\s*$'), Lt.Trim);
  Chk(ckF2ListTagsProjA, TRegEx.IsMatch(Lt, '(?m)^\s*' + WantA.ToString + '\s+ProjA\s*$'), Lt.Trim);
  P:= TD1.Spawn(['doc-forget', '--scope', Shared, '--project', 'ProjB', '--apply', '--no-backup'], FWork);
  Chk(ckF2ForgetRan, P.ExitCode = 0, LastLine(P.StdOut + P.StdErr));
  Chk(ckF2CountsIncludeContinuation, TD1.M(P.StdOut + P.StdErr, '85 tag\(s\) removed, 0 renamed, 84 entr\(y/ies\) dropped, 3 line\(s\) dropped'), LastLine(P.StdOut + P.StdErr));
  Chk(ckF2NoProjBLeft, TagCount(TD1.Get(Shared), 'ProjB') = 0, 'left ' + TagCount(TD1.Get(Shared), 'ProjB').ToString);
  Es:= Entries(CalledFrom(Logical(BlockLines(Shared, '^procedure Target;'))));
  Joined:= string.Join(' | ', Es);
  Cnt:= 0;
  for var S: string in Es do if TD1.M(S, 'uZ\.') then Inc(Cnt);
  Chk(ckF2TargetZGone, Cnt = 0, Joined);
  Chk(ckF2TargetSharedBecameA, Contains(Es, '[ProjA]uX.Foo (uX.pas)'), Joined);
  Chk(ckF2TargetKeepsA, Contains(Es, '[ProjA]uA.A1 (uA.pas)') and Contains(Es, '[ProjA]uA.A2 (uA.pas)'), Joined);
  Blk2:= BlockLines(Shared, '^procedure Target2;');
  var B2: string:= string.Join(#10, Blk2);
  Chk(ckF2Target2DroppedWhole, not TD1.M(B2, 'RemoteCaller|Called from'), B2.Replace(#10, ' / '));
  Chk(ckF2Target2FenceIntact, TD1.M(B2, 'drag-lint:auto BEGIN') and TD1.M(B2, 'drag-lint:auto END'), B2.Replace(#10, ' / '));
  Chk(ckF3NoBareLfAfterForget, BareLfCount(Shared) = 0, 'bare LF ' + BareLfCount(Shared).ToString);
  // F4: wrapped fresh render (F2 rewrote Shared.pas: reindex first)
  TDLEngine.Run(['index', '--project', DprA, '--db', DbA], FWork);
  P:= TD1.Spawn(['document', '--unit', Wide, '--db', DbA, '--apply', '--no-backup'], FWork);
  Chk(ckF4DocumentRan, P.ExitCode = 0, LastLine(P.StdOut + P.StdErr));
  var Blk4: TArray<string>:= BlockLines(Wide, '^procedure Target4;');
  var Es4: TArray<string>:= Entries(CalledFrom(Logical(Blk4)));
  Chk(ckF4Entries180, Length(Es4) = CWideCallers + CFar, Length(Es4).ToString + ' entries');
  Chk(ckF4NoDuplicates, DupCount(Es4, True) = 0, 'duplicates');
  Chk(ckF4AllProjATagged, CountStarting(Es4, '[ProjA]uW.W') = CWideCallers, CountStarting(Es4, '[ProjA]uW.W').ToString + ' tagged');
  Chk(ckF4Keeps30ProjB, CountStarting(Es4, '[ProjB]uZ.Far') = CFar, 'ProjB-only entries');
  Cnt:= 0;
  for var L: string in Blk4 do if TD1.M(L, 'uW\.W') then Inc(Cnt);
  Chk(ckF4Wrapped, Cnt > 1, 'physical lines ' + Cnt.ToString);
  Chk(ckF4LinesWithinLimit, MaxLineLen(Wide) <= CMaxCols, 'max ' + MaxLineLen(Wide).ToString);
  TDLEngine.Run(['index', '--project', DprA, '--db', DbA], FWork);
  H:= TD1.Md5(Wide);
  P:= TD1.Spawn(['document', '--unit', Wide, '--db', DbA, '--apply', '--no-backup'], FWork);
  Chk(ckF4SecondRunNoOp, H = TD1.Md5(Wide), LastLine(P.StdOut + P.StdErr));
  // F5: legacy
  P:= TD1.Spawn(['doc-forget', '--scope', Legacy, '--project', 'ProjC', '--apply', '--no-backup'], FWork);
  Chk(ckF5ForgetRan, P.ExitCode = 0, LastLine(P.StdOut + P.StdErr));
  var Fact5: string:= '';
  Cnt:= 0;
  for var L: string in BlockLines(Legacy, '^procedure Old;') do
    if TD1.M(L, 'uZ\.|uA\.') then
    begin
      Inc(Cnt);
      Fact5:= Fact5 + (if Fact5 = '' then '' else ' ') + L;
    end;
  Chk(ckF5StaysOneLine, Cnt = 1, Cnt.ToString + ' lines');
  Chk(ckF5StillLegacy, not TD1.M(Fact5, '<para>'), Fact5);
  Chk(ckF5ProjCGone, not TD1.M(Fact5, 'uC\.C1'), Fact5);
  Chk(ckF5TagsKept, (TagCount(Fact5, 'ProjA') = 1) and (TagCount(Fact5, 'ProjB') = CLegacyB), Format('ProjA %d, ProjB %d', [TagCount(Fact5, 'ProjA'), TagCount(Fact5, 'ProjB')]));
  Chk(ckF5ControlOverLong, MaxLineLen(Legacy) > CMaxCols, 'max ' + MaxLineLen(Legacy).ToString);
  Chk(ckF3NoBareLfAfterLegacy, BareLfCount(Legacy) = 0, 'bare LF ' + BareLfCount(Legacy).ToString);
end;

procedure TDLD2b3FactWrapReadersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3FactWrapReadersTest.SetupIndexed;
begin
  Pass(ckSetupIndexed);
end;
procedure TDLD2b3FactWrapReadersTest.SetupTargetSpansThreeLines;
begin
  Pass(ckSetupTargetSpansThreeLines);
end;
procedure TDLD2b3FactWrapReadersTest.SetupWithinLimit;
begin
  Pass(ckSetupWithinLimit);
end;
procedure TDLD2b3FactWrapReadersTest.F1DocumentRan;
begin
  Pass(ckF1DocumentRan);
end;
procedure TDLD2b3FactWrapReadersTest.F1TargetNoDuplicates;
begin
  Pass(ckF1TargetNoDuplicates);
end;
procedure TDLD2b3FactWrapReadersTest.F1TargetMergedA3;
begin
  Pass(ckF1TargetMergedA3);
end;
procedure TDLD2b3FactWrapReadersTest.F1TargetKeepsZ1;
begin
  Pass(ckF1TargetKeepsZ1);
end;
procedure TDLD2b3FactWrapReadersTest.F1TargetKeepsZ2;
begin
  Pass(ckF1TargetKeepsZ2);
end;
procedure TDLD2b3FactWrapReadersTest.F1TargetKeepsZ3;
begin
  Pass(ckF1TargetKeepsZ3);
end;
procedure TDLD2b3FactWrapReadersTest.F1TargetSharedTags;
begin
  Pass(ckF1TargetSharedTags);
end;
procedure TDLD2b3FactWrapReadersTest.F1TargetEightEntries;
begin
  Pass(ckF1TargetEightEntries);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target2NoDuplicates;
begin
  Pass(ckF1Target2NoDuplicates);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target2Keeps40;
begin
  Pass(ckF1Target2Keeps40);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target2MergedA1;
begin
  Pass(ckF1Target2MergedA1);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target2Wrapped;
begin
  Pass(ckF1Target2Wrapped);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target2CoveredByAfterList;
begin
  Pass(ckF1Target2CoveredByAfterList);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target2ParaBalanced;
begin
  Pass(ckF1Target2ParaBalanced);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target3Keeps40Once;
begin
  Pass(ckF1Target3Keeps40Once);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target3RenderedFacts;
begin
  Pass(ckF1Target3RenderedFacts);
end;
procedure TDLD2b3FactWrapReadersTest.F1Target3Wrapped;
begin
  Pass(ckF1Target3Wrapped);
end;
procedure TDLD2b3FactWrapReadersTest.F1LinesWithinLimit;
begin
  Pass(ckF1LinesWithinLimit);
end;
procedure TDLD2b3FactWrapReadersTest.F3NoBareLfAfterMerge;
begin
  Pass(ckF3NoBareLfAfterMerge);
end;
procedure TDLD2b3FactWrapReadersTest.F1SecondRunNoOp;
begin
  Pass(ckF1SecondRunNoOp);
end;
procedure TDLD2b3FactWrapReadersTest.F2ListTagsProjB;
begin
  Pass(ckF2ListTagsProjB);
end;
procedure TDLD2b3FactWrapReadersTest.F2ListTagsProjA;
begin
  Pass(ckF2ListTagsProjA);
end;
procedure TDLD2b3FactWrapReadersTest.F2ForgetRan;
begin
  Pass(ckF2ForgetRan);
end;
procedure TDLD2b3FactWrapReadersTest.F2CountsIncludeContinuation;
begin
  Pass(ckF2CountsIncludeContinuation);
end;
procedure TDLD2b3FactWrapReadersTest.F2NoProjBLeft;
begin
  Pass(ckF2NoProjBLeft);
end;
procedure TDLD2b3FactWrapReadersTest.F2TargetZGone;
begin
  Pass(ckF2TargetZGone);
end;
procedure TDLD2b3FactWrapReadersTest.F2TargetSharedBecameA;
begin
  Pass(ckF2TargetSharedBecameA);
end;
procedure TDLD2b3FactWrapReadersTest.F2TargetKeepsA;
begin
  Pass(ckF2TargetKeepsA);
end;
procedure TDLD2b3FactWrapReadersTest.F2Target2DroppedWhole;
begin
  Pass(ckF2Target2DroppedWhole);
end;
procedure TDLD2b3FactWrapReadersTest.F2Target2FenceIntact;
begin
  Pass(ckF2Target2FenceIntact);
end;
procedure TDLD2b3FactWrapReadersTest.F3NoBareLfAfterForget;
begin
  Pass(ckF3NoBareLfAfterForget);
end;
procedure TDLD2b3FactWrapReadersTest.F4DocumentRan;
begin
  Pass(ckF4DocumentRan);
end;
procedure TDLD2b3FactWrapReadersTest.F4Entries180;
begin
  Pass(ckF4Entries180);
end;
procedure TDLD2b3FactWrapReadersTest.F4NoDuplicates;
begin
  Pass(ckF4NoDuplicates);
end;
procedure TDLD2b3FactWrapReadersTest.F4AllProjATagged;
begin
  Pass(ckF4AllProjATagged);
end;
procedure TDLD2b3FactWrapReadersTest.F4Keeps30ProjB;
begin
  Pass(ckF4Keeps30ProjB);
end;
procedure TDLD2b3FactWrapReadersTest.F4Wrapped;
begin
  Pass(ckF4Wrapped);
end;
procedure TDLD2b3FactWrapReadersTest.F4LinesWithinLimit;
begin
  Pass(ckF4LinesWithinLimit);
end;
procedure TDLD2b3FactWrapReadersTest.F4SecondRunNoOp;
begin
  Pass(ckF4SecondRunNoOp);
end;
procedure TDLD2b3FactWrapReadersTest.F5ForgetRan;
begin
  Pass(ckF5ForgetRan);
end;
procedure TDLD2b3FactWrapReadersTest.F5StaysOneLine;
begin
  Pass(ckF5StaysOneLine);
end;
procedure TDLD2b3FactWrapReadersTest.F5StillLegacy;
begin
  Pass(ckF5StillLegacy);
end;
procedure TDLD2b3FactWrapReadersTest.F5ProjCGone;
begin
  Pass(ckF5ProjCGone);
end;
procedure TDLD2b3FactWrapReadersTest.F5TagsKept;
begin
  Pass(ckF5TagsKept);
end;
procedure TDLD2b3FactWrapReadersTest.F5ControlOverLong;
begin
  Pass(ckF5ControlOverLong);
end;
procedure TDLD2b3FactWrapReadersTest.F3NoBareLfAfterLegacy;
begin
  Pass(ckF3NoBareLfAfterLegacy);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3FactWrapReadersTest);

end.
