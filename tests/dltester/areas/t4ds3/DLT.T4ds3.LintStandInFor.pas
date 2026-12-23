unit DLT.T4ds3.LintStandInFor;

/// <summary>Twin of run_lint_stand_in_for.ps1: `lint &lt;snapshot&gt; --stand-in-for &lt;real&gt;` analyses the snapshot text but answers as the real file (store membership, file id, reported path): the findings equal the real file's byte for byte, no output or message names the snapshot or the materialised stand-in folder, a forward-slash run never writes to the real source file, and the per-process stand-in folder is removed at exit while a dead owner's is swept and a live one's is kept.</summary>
/// <remarks>All 14 checks (1:1 by name; the runner's B8 own-directory check carries the child pid in its name, the twin has no pid, so it asserts that after the run no stand-in folder other than the planted live one remains in the private temp root, which fails exactly when the engine's own folder leaked). The private temp root is passed through TEMP / TMP for the one spawn only. Fixtures stand_in_for\fixture.pas.txt + ucfg.pas.txt (the record in a second unit since QRULES24 resolves a same-unit record method without the store). Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_stand_in_for.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintStandInForTest = class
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
    procedure T1LintStandInForCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

/// <summary>The finding lines of an engine output, joined by LF (the runner's Findings).</summary>
function FindingsOf(const pText: string): string;
begin
  Result:= '';
  for var S: string in pText.Replace(#13, '').Split([#10]) do
    if TT43.Rx(S, '\[(error|warning|info|hint)\]\s+[a-z0-9-]+:') then
      Result:= Result + (if Result = '' then '' else #10) + S;
end;

/// <summary>Number of used-before-assignment lines.</summary>
function UbaCount(const pText: string): Integer;
begin
  Result:= 0;
  for var S: string in pText.Replace(#13, '').Split([#10]) do
    if TT43.Rx(S, 'used-before-assignment') then
      Inc(Result);
end;

procedure TDLT4ds3LintStandInForTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3standin');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    Fx.Put('proj\uCfg.pas', TT43.Fix('stand_in_for\ucfg.pas.txt'));  // QRULES24: the record is in another unit, so only the store resolves R.Init
    Fx.Put('proj\uStandIn.pas', TT43.Fix('stand_in_for\fixture.pas.txt'));
    var Real: string:= Fx.P('proj\uStandIn.pas');
    var Db: string:= Fx.P('standin.sqlite');
    TT43.IndexSane(Fx, Fx.P('proj'), Db, FRec);
    var Snap: string:= Fx.P('snap\drag-lint-live-1787955386000.pas');
    Fx.Put('snap\drag-lint-live-1787955386000.pas', Fx.Text('proj\uStandIn.pas'));
    var RealOut: string:= TT3.Go(Fx, ['lint', Real, '--db', Db, '--rules-dir', Rules]).Both;
    var SnapBare: string:= TT3.Go(Fx, ['lint', Snap, '--db', Db, '--rules-dir', Rules]).Both;
    var SnapStand: string:= TT3.Go(Fx, ['lint', Snap, '--stand-in-for', Real, '--db', Db, '--rules-dir', Rules]).Both;
    FRec.Add('B1  the real file, store-backed, is SILENT about the record local', UbaCount(RealOut) = 0, RealOut);
    FRec.Add('B2  CONTROL: the same text at a temp path, WITHOUT --stand-in-for, differs', UbaCount(SnapBare) >= 1, SnapBare);
    FRec.Add('B0  ANTI-VACUITY: the real store-backed run produces findings to compare', FindingsOf(RealOut).Trim <> '', RealOut);
    FRec.Add('B3  --stand-in-for reproduces the real file findings EXACTLY', (FindingsOf(SnapStand) = FindingsOf(RealOut)) and (FindingsOf(RealOut).Trim <> ''),
      'real:' + #10 + FindingsOf(RealOut) + #10 + 'stand-in:' + #10 + FindingsOf(SnapStand));
    FRec.Add('B4  no output line names the snapshot path', not TT43.Rx(SnapStand, TRegEx.Escape(Snap)), SnapStand);
    var Dbg: string:= TT43.GoEnv(Fx, 'DRAGLINT_DEBUG', '1', ['lint', Snap, '--stand-in-for', Real, '--db', Db, '--rules-dir', Rules]).Both;
    FRec.Add('B5  the store resolved for the stand-in identity (store=True, fid<>0)', TT43.Rx(Dbg, 'store=True') and not TT43.Rx(Dbg, 'fid=0\b'), Dbg);
    var FwdReal: string:= Real.Replace('\', '/');
    var FwdSnap: string:= Snap.Replace('\', '/');
    var Before: TDateTime:= TFile.GetLastWriteTimeUtc(Real);
    var FwdOut: string:= TT3.Go(Fx, ['lint', FwdSnap, '--stand-in-for', FwdReal, '--db', Db, '--rules-dir', Rules]).Both;
    FRec.Add('B6  a forward-slash --stand-in-for does NOT write to the real source file', SameDateTime(Before, TFile.GetLastWriteTimeUtc(Real)),
      'the real file mtime moved -- the materialisation escaped the temp directory and wrote into the source tree');
    FRec.Add('B6b CONTROL: that same forward-slash run still produced the findings', FindingsOf(FwdOut).Trim <> '', FwdOut);
    FRec.Add('B7  no finding MESSAGE names the materialised stand-in directory', not TT43.Rx(SnapStand, 'drag-lint-standin-\d+'), SnapStand);
    var TmpRoot: string:= Fx.P('tmp');
    var DeadDir: string:= TPath.Combine(TmpRoot, 'drag-lint-standin-2147480001');
    var LiveDir: string:= TPath.Combine(TmpRoot, 'drag-lint-standin-' + IntToStr(GetCurrentProcessId));
    TDirectory.CreateDirectory(DeadDir);
    TDirectory.CreateDirectory(LiveDir);
    TFile.WriteAllText(TPath.Combine(DeadDir, 'uStale.pas'), 'unit uStale; interface implementation end.', TEncoding.ASCII);
    var B8: string:= TT43.GoEnvs(Fx, ['TEMP=' + TmpRoot, 'TMP=' + TmpRoot], ['lint', Snap, '--stand-in-for', Real, '--db', Db, '--rules-dir', Rules]).StdOut;
    var Own: Integer:= 0;
    for var D: string in TDirectory.GetDirectories(TmpRoot, 'drag-lint-standin-*') do
      if not SameText(D, LiveDir) and not SameText(D, DeadDir) then
        Inc(Own);
    FRec.Add('B8  CONTROL: the stand-in run produced findings (it really materialised)', TT43.Rx(B8, 'finding'), 'the run did nothing, so B8 would pass vacuously');
    FRec.Add('B8  the run''s OWN stand-in directory is gone after it exits', Own = 0, Format('%d stand-in folder(s) of the engine left in %s', [Own, TmpRoot]));
    FRec.Add('B9  a DEAD owner''s stand-in directory is swept', not TDirectory.Exists(DeadDir), DeadDir);
    FRec.Add('B9b CONTROL: a LIVE process''s stand-in directory is kept', TDirectory.Exists(LiveDir), LiveDir);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintStandInForTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintStandInForTest.T1LintStandInForCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintStandInForCheck', ['SANITY: fixture indexed with no errors', 'B1  the real file, store-backed, is SILENT about the record local',
    'B2  CONTROL: the same text at a temp path, WITHOUT --stand-in-for, differs', 'B0  ANTI-VACUITY: the real store-backed run produces findings to compare',
    'B3  --stand-in-for reproduces the real file findings EXACTLY', 'B4  no output line names the snapshot path',
    'B5  the store resolved for the stand-in identity (store=True, fid<>0)', 'B6  a forward-slash --stand-in-for does NOT write to the real source file',
    'B6b CONTROL: that same forward-slash run still produced the findings', 'B7  no finding MESSAGE names the materialised stand-in directory',
    'B8  CONTROL: the stand-in run produced findings (it really materialised)', 'B8  the run''s OWN stand-in directory is gone after it exits',
    'B9  a DEAD owner''s stand-in directory is swept', 'B9b CONTROL: a LIVE process''s stand-in directory is kept']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintStandInForTest);

end.
