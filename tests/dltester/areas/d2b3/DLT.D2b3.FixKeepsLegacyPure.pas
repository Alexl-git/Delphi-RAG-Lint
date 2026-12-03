unit DLT.D2b3.FixKeepsLegacyPure;

/// <summary>A regeneration keeps the legacy Pure para line the checker accepts; --migrate-pure drops it (run_doc_fix_keeps_legacy_pure.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_fix_keeps_legacy_pure.ps1 (19 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Identifies one recorded check of the fixture.</summary>
  TChkId = (ckSetupIndexBuilt,
    ckSetupBlocksWritten,
    ckSetupBumpBlock,
    ckSetupNoPurityLine,
    ckSetupPureInjected,
    ckSetupGhostLanded,
    ckSetupReindexed,
    ckControl1Stale,
    ckControl1Fixable,
    ckFixGhostGone,
    ckFixRealCallerKept,
    ckFixPureKept,
    ckFixStillAsciiCrlf,
    ckAgreeCheckerCurrent,
    ckAgreeFixerIdempotent,
    ckDocGhostGone,
    ckDocPureKept,
    ckMigrateDropsPure,
    ckMigrateRegenerated);

  /// <summary>Stale managed block with a hand-injected legacy Pure line, repaired by lint --fix and document --apply.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3FixKeepsLegacyPureTest = class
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
    /// <summary>setup: index built.</summary>
    [Test] procedure SetupIndexBuilt;
    /// <summary>setup: fact blocks engine-written.</summary>
    [Test] procedure SetupBlocksWritten;
    /// <summary>setup: Bump has a managed block naming its caller.</summary>
    [Test] procedure SetupBumpBlock;
    /// <summary>setup: the fresh render carries no purity line for Bump.</summary>
    [Test] procedure SetupNoPurityLine;
    /// <summary>setup: legacy Pure line injected into Bump's own block.</summary>
    [Test] procedure SetupPureInjected;
    /// <summary>setup: ghost caller landed in Bump's own block.</summary>
    [Test] procedure SetupGhostLanded;
    /// <summary>setup: reindexed after the edits.</summary>
    [Test] procedure SetupReindexed;
    /// <summary>CONTROL-1 the ghost makes the block stale.</summary>
    [Test] procedure Control1Stale;
    /// <summary>CONTROL-1 and the repair is offered.</summary>
    [Test] procedure Control1Fixable;
    /// <summary>CASE-FIX the fix RAN: the ghost caller is gone.</summary>
    [Test] procedure FixGhostGone;
    /// <summary>CASE-FIX the real caller survived.</summary>
    [Test] procedure FixRealCallerKept;
    /// <summary>CASE-FIX the Pure para is KEPT by the regeneration.</summary>
    [Test] procedure FixPureKept;
    /// <summary>CASE-FIX the file is still 7-bit ASCII with CRLF.</summary>
    [Test] procedure FixStillAsciiCrlf;
    /// <summary>CASE-AGREE checker: the block the fixer wrote is current.</summary>
    [Test] procedure AgreeCheckerCurrent;
    /// <summary>CASE-AGREE fixer: a second --fix --apply is byte-identical.</summary>
    [Test] procedure AgreeFixerIdempotent;
    /// <summary>CASE-DOC document --apply removed the ghost.</summary>
    [Test] procedure DocGhostGone;
    /// <summary>CASE-DOC document --apply KEPT the Pure para.</summary>
    [Test] procedure DocPureKept;
    /// <summary>CONTROL-2 document --migrate-pure DROPS the legacy line.</summary>
    [Test] procedure MigrateDropsPure;
    /// <summary>CONTROL-2 and still regenerated the rest.</summary>
    [Test] procedure MigrateRegenerated;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir;

const
  CProjName = 'Pure.dpr';
  CMaxAscii = 127;

procedure TDLD2b3FixKeepsLegacyPureTest.Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
begin
  FFlags[pIdx]:= pOk;
  FMsgs[pIdx]:= pMsg;
end;

procedure TDLD2b3FixKeepsLegacyPureTest.Pass(pIdx: TChkId);
begin
  Assert.IsTrue(FFlags[pIdx], FMsgs[pIdx]);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.SetupFixture;

  function Block(const pPath: string): string;
  begin
    Result:= TD1.BlockAbove(TD1.Lines(TD1.Get(pPath)), 'procedure Bump;');
  end;

  function InjectPure(const pPath: string): Integer;
  begin
    Result:= -1;
    var Ls: TStringList:= TStringList.Create;
    try
      Ls.Text:= TD1.Get(pPath);
      var D: Integer:= -1;
      for var I: Integer:= 0 to Ls.Count - 1 do
        if TD1.M(Ls[I], 'procedure Bump;') then
        begin
          D:= I;
          Break;
        end;
      if D < 0 then Exit;
      for var I: Integer:= D - 1 downto 0 do
      begin
        if not TD1.M(Ls[I], '^\s*///') then Break;
        if TD1.M(Ls[I], 'drag-lint:auto BEGIN') then
        begin
          Ls.Insert(I + 1, '/// <para>Pure</para>');
          TD1.Put(pPath, Ls.Text);
          Exit(I + 1);
        end;
      end;
    finally
      Ls.Free;
    end;
  end;

begin
  FWork:= TDLWorkDir.New('d2b3keeppure');
  var Proj: string:= FWork + '\proj';
  TDirectory.CreateDirectory(Proj);
  var UPure: string:= Proj + '\uPure.pas';
  var Dpr: string:= Proj + '\' + CProjName;
  TD1.Put(UPure, 'unit uPure;'#10'interface'#10'procedure Bump;'#10'procedure UseIt;'#10'implementation'#10'var G: Integer;'#10 +
    'procedure Bump;'#10'begin'#10'  Inc(G);'#10'end;'#10'procedure UseIt;'#10'begin'#10'  Bump;'#10'  Bump;'#10'end;'#10'end.');
  TD1.Put(Dpr, 'program Pure;'#10'uses uPure in ''uPure.pas'';'#10'begin'#10'end.');
  var Db: string:= FWork + '\pure.sqlite';
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  Chk(ckSetupIndexBuilt, R.ExitCode = 0, 'exit ' + R.ExitCode.ToString);
  var P: TDLProcResult;
  P:= TD1.Spawn(['document', '--unit', UPure, '--db', Db, '--apply'], FWork);
  Chk(ckSetupBlocksWritten, P.ExitCode = 0, 'exit ' + P.ExitCode.ToString);
  var Blk: string:= Block(UPure);
  Chk(ckSetupBumpBlock, TD1.M(Blk, 'Called from: uPure\.UseIt'), Blk);
  Chk(ckSetupNoPurityLine, (not TD1.M(Blk, 'Effect-free')) and (not TD1.M(Blk, '<para>Pure</para>')), Blk);
  var I1: Integer:= InjectPure(UPure);
  Chk(ckSetupPureInjected, I1 >= 0, 'line ' + I1.ToString);
  TD1.Put(UPure, TD1.Get(UPure).Replace('Called from: uPure.UseIt (uPure.pas)', 'Called from: uPure.NoSuchCaller (uPure.pas), uPure.UseIt (uPure.pas)'));
  Blk:= Block(UPure);
  Chk(ckSetupGhostLanded, TD1.M(Blk, 'NoSuchCaller'), Blk);
  R:= TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  Chk(ckSetupReindexed, R.ExitCode = 0, 'exit ' + R.ExitCode.ToString);
  TFile.Copy(UPure, UPure + '.aged', True);
  var D: string:= TD1.Spawn(['doc-drift', '--qname', 'uPure.Bump', '--db', Db], FWork).Both;
  Chk(ckControl1Stale, TD1.M(D, 'ddFactsBlockStale'), D.Trim);
  Chk(ckControl1Fixable, TD1.M(D, '\[FIXABLE\]'), D.Trim);
  TD1.Spawn(['lint', UPure, '--db', Db, '--project-rules', '--rule', 'doc-engine-refresh', '--fix', '--apply', '--no-compile-gate'], FWork);
  Blk:= Block(UPure);
  Chk(ckFixGhostGone, not TD1.M(Blk, 'NoSuchCaller'), Blk);
  Chk(ckFixRealCallerKept, TD1.M(Blk, 'uPure\.UseIt'), Blk);
  Chk(ckFixPureKept, TD1.M(Blk, '<para>Pure</para>'), Blk);
  var Bytes: TBytes:= TFile.ReadAllBytes(UPure);
  var High7: Boolean:= False;
  for var B: Byte in Bytes do
    if B > CMaxAscii then High7:= True;
  Chk(ckFixStillAsciiCrlf, (not High7) and (not TRegEx.IsMatch(TFile.ReadAllText(UPure, TEncoding.ANSI), '(?<!\r)\n')), 'bytes');
  TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  D:= TD1.Spawn(['doc-drift', '--qname', 'uPure.Bump', '--db', Db], FWork).Both;
  Chk(ckAgreeCheckerCurrent, not TD1.M(D, 'ddFactsBlockStale'), D.Trim);
  var H0: string:= TD1.Md5(UPure);
  TD1.Spawn(['lint', UPure, '--db', Db, '--project-rules', '--rule', 'doc-engine-refresh', '--fix', '--apply', '--no-compile-gate'], FWork);
  var H1: string:= TD1.Md5(UPure);
  Chk(ckAgreeFixerIdempotent, H0 = H1, H0 + ' vs ' + H1);
  TFile.Copy(UPure + '.aged', UPure, True);
  TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  TD1.Spawn(['document', '--unit', UPure, '--db', Db, '--apply'], FWork);
  Blk:= Block(UPure);
  Chk(ckDocGhostGone, not TD1.M(Blk, 'NoSuchCaller'), Blk);
  Chk(ckDocPureKept, TD1.M(Blk, '<para>Pure</para>'), Blk);
  TFile.Copy(UPure + '.aged', UPure, True);
  TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  TD1.Spawn(['document', '--unit', UPure, '--db', Db, '--apply', '--migrate-pure'], FWork);
  Blk:= Block(UPure);
  Chk(ckMigrateDropsPure, not TD1.M(Blk, '<para>Pure</para>'), Blk);
  Chk(ckMigrateRegenerated, not TD1.M(Blk, 'NoSuchCaller'), Blk);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.SetupIndexBuilt;
begin
  Pass(ckSetupIndexBuilt);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.SetupBlocksWritten;
begin
  Pass(ckSetupBlocksWritten);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.SetupBumpBlock;
begin
  Pass(ckSetupBumpBlock);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.SetupNoPurityLine;
begin
  Pass(ckSetupNoPurityLine);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.SetupPureInjected;
begin
  Pass(ckSetupPureInjected);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.SetupGhostLanded;
begin
  Pass(ckSetupGhostLanded);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.SetupReindexed;
begin
  Pass(ckSetupReindexed);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.Control1Stale;
begin
  Pass(ckControl1Stale);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.Control1Fixable;
begin
  Pass(ckControl1Fixable);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.FixGhostGone;
begin
  Pass(ckFixGhostGone);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.FixRealCallerKept;
begin
  Pass(ckFixRealCallerKept);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.FixPureKept;
begin
  Pass(ckFixPureKept);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.FixStillAsciiCrlf;
begin
  Pass(ckFixStillAsciiCrlf);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.AgreeCheckerCurrent;
begin
  Pass(ckAgreeCheckerCurrent);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.AgreeFixerIdempotent;
begin
  Pass(ckAgreeFixerIdempotent);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.DocGhostGone;
begin
  Pass(ckDocGhostGone);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.DocPureKept;
begin
  Pass(ckDocPureKept);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.MigrateDropsPure;
begin
  Pass(ckMigrateDropsPure);
end;

procedure TDLD2b3FixKeepsLegacyPureTest.MigrateRegenerated;
begin
  Pass(ckMigrateRegenerated);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3FixKeepsLegacyPureTest);

end.
