unit DLT.V169ppinc.Lsp;

/// <summary>1.69 PP-INC (READER half, plan rows 149-EX2 / 150-EX2-READERS): the language server's
/// `draglint/inactiveRegions` greys a unit's own inactive branches and an include's branches as
/// its HOSTS evaluated them.</summary>
/// <remarks>U1-U3 pin the pure functions (InactiveLineRanges / IncludeInactiveRanges); L1-L4 run
/// one `lsp` session (the spawned engine) on an index of tests\fixtures\v169\pp_inc_hosts: L1 the
/// unit route (HostA's NEVER_DEF body, line 13 = 0-based 12) is the positive control, L2 ppi.inc
/// pinned to HostB (IFDEF body, 0-based 2), L3 pinned to HostA (ELSE body, 0-based 4), L4 no host:
/// the hosts disagree, so nothing is greyed (source hosts-intersect). Category v169ppinc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The inactive-regions reader: pure functions and the LSP request.</summary>
  [TestFixture]
  [Category('v169ppinc')]
  TDLV169PpIncLspTest = class
  strict private
    FDir: string;
  public
    /// <summary>Creates the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>U1: an inactive branch greys the lines strictly between its directives; adjacent
    /// ranges merge; an active branch greys nothing.</summary>
    [Test] procedure U1_InactiveLineRanges;
    /// <summary>U2: two disagreeing answers intersect to the lines inactive under both.</summary>
    [Test] procedure U2_IntersectHosts;
    /// <summary>U3: a pinned host picks its own answer; an unknown host answers none.</summary>
    [Test] procedure U3_PinnedHost;
    /// <summary>L1-L4 over one LSP session (see the unit remarks).</summary>
    [Test] procedure L1_L4_LspSession;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Model,
  DRagLint.LSP.Feature.InactiveRegions,
  DLT.WorkDir,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.V169ppinc.Store;

const
  M_INACT = 'draglint/inactiveRegions';

function Br(pBranch, pStart, pEnd: Integer; pActive: Boolean): TPpRegionRow;
begin
  Result:= Default(TPpRegionRow);
  Result.Branch   := pBranch;
  Result.StartLine:= pStart;
  Result.EndLine  := pEnd;
  Result.Active   := pActive;
end;

function RangesText(const pR: TArray<TLspLineRange>): string;
begin
  Result:= '';
  for var R: TLspLineRange in pR do
    Result:= Result + (if Result = '' then '' else ' ') + IntToStr(R.StartLine0) + '-' + IntToStr(R.EndLine0);
end;

function Variant(const pHost: string; const pRegs: TArray<TPpRegionRow>): TPpIncVariant;
begin
  Result.Hosts  := [pHost];
  Result.Regions:= pRegs;
end;

{ `source|start-end ...` of one reply: the result's source and its ranges (0-based start line, end line exclusive). }
function ReplyText(pR: TT4fRpcResult; pId: Integer): string;
begin
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is not TJSONObject then
  begin
    var Err: TJSONObject:= pR.ErrorOf(pId);
    Exit('<no result' + (if Err <> nil then ': ' + Err.ToJSON else '') + '; messages=' + IntToStr(Length(pR.Messages)) +
      '; out=' + Copy(pR.Proc.Both, 1, 600) + '>');  // dl:ok magic-literal@3731, large-magic-number@3731 -- diagnostic excerpt length; REVIEWED 2026-12-15 v169 INT-ROLL6: line numbers and excerpt length of the test case
  end;
  Result:= TJSONObject(V).GetValue<string>('source', '?') + '|';
  var Arr: TJSONArray:= TJSONObject(V).GetValue('ranges') as TJSONArray;
  if Arr = nil then Exit(Result + '<no ranges>');
  for var I: Integer:= 0 to Arr.Count - 1 do
    Result:= Result + (if I = 0 then '' else ' ') + IntToStr(Arr.Items[I].GetValue<Integer>('start.line', -1)) + '-' +
      IntToStr(Arr.Items[I].GetValue<Integer>('end.line', -1));
end;

procedure TDLV169PpIncLspTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v169ppinc-lsp');
end;

procedure TDLV169PpIncLspTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169PpIncLspTest.U1_InactiveLineRanges;
begin
  { IFDEF 2..4 active, ELSE 4..6 inactive -> line 5 (0-based 4); a second region 6..9 inactive -> 7-8 (0-based 6-7) }
  Assert.AreEqual('4-4 6-7', RangesText(InactiveLineRanges([Br(0, 2, 4, True), Br(1, 4, 6, False), Br(0, 6, 9, False)])));  // dl:ok magic-literal@9a15 -- REVIEWED 2026-12-15 v169 INT-ROLL6: line numbers and excerpt length of the test case
  Assert.AreEqual('', RangesText(InactiveLineRanges([Br(0, 2, 3, False)])), 'adjacent directives: no body line');  // dl:ok magic-literal@319a -- REVIEWED 2026-12-15 v169 INT-ROLL6: line numbers and excerpt length of the test case
end;

procedure TDLV169PpIncLspTest.U2_IntersectHosts;
var
  Src: string;
begin
  { host X: lines 3-5 inactive (0-based 2-4); host Y: lines 4-8 (0-based 3-7) -> both: 0-based 3-4 }
  var R: TArray<TLspLineRange>:= IncludeInactiveRanges([Variant('C:\x\X.pas', [Br(0, 2, 6, False)]),  // dl:ok hardcoded-absolute-path@bd49, magic-literal@bd49 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened; REVIEWED 2026-12-15 v169 INT-ROLL6: line numbers and excerpt length of the test case
    Variant('C:\x\Y.pas', [Br(0, 3, 9, False)])], '', Src);  // dl:ok hardcoded-absolute-path@a67c, magic-literal@a67c -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened; REVIEWED 2026-12-15 v169 INT-ROLL6: line numbers and excerpt length of the test case
  Assert.AreEqual('hosts-intersect', Src);
  Assert.AreEqual('3-4', RangesText(R));
  R:= IncludeInactiveRanges([Variant('C:\x\X.pas', [Br(0, 2, 6, False)])], '', Src);  // dl:ok hardcoded-absolute-path@03ac, magic-literal@03ac -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened; REVIEWED 2026-12-15 v169 INT-ROLL6: line numbers and excerpt length of the test case
  Assert.AreEqual('hosts|2-4', Src + '|' + RangesText(R), 'one answer is taken whole');
end;

procedure TDLV169PpIncLspTest.U3_PinnedHost;
var
  Src: string;
begin
  var Vs: TArray<TPpIncVariant>:= [Variant('C:\x\X.pas', [Br(0, 2, 6, False)]), Variant('C:\x\Y.pas', [Br(0, 3, 9, False)])];  // dl:ok hardcoded-absolute-path@3cd6, magic-literal@3cd6 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened; REVIEWED 2026-12-15 v169 INT-ROLL6: line numbers and excerpt length of the test case
  Assert.AreEqual('host|3-7', (function: string
    begin
      var R: TArray<TLspLineRange>:= IncludeInactiveRanges(Vs, 'c:\X\y.PAS', Src);  // dl:ok hardcoded-absolute-path@8ab0 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened
      Result:= Src + '|' + RangesText(R);
    end)(), 'the pinned host decides (path compare ignores case)');
  Assert.AreEqual(0, Integer(Length(IncludeInactiveRanges(Vs, 'C:\x\Z.pas', Src))));  // dl:ok hardcoded-absolute-path@a408 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened
  Assert.AreEqual('none', Src, 'a host that never entered the include answers none');
end;

procedure TDLV169PpIncLspTest.L1_L4_LspSession;
var
  Work, Db: string;
begin
  PpIncIndexCopy(FDir, 'lsp', Work, Db);
  var IncUri: string:= TT4fRpc.FileUri(TPath.Combine(Work, 'ppi.inc'));
  var DocParams: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(IncUri) + '}';
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Work, TT4fDb.Guard(Db), [
    TT4fLspReq.Req(M_INACT, '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(TPath.Combine(Work, 'HostA.pas'))) + '}}'),  // 11
    TT4fLspReq.Req(M_INACT, DocParams + ',"host":' + TT4fRpc.JStr(TT4fRpc.FileUri(TPath.Combine(Work, 'HostB.pas'))) + '}'),      // 12
    TT4fLspReq.Req(M_INACT, DocParams + ',"host":' + TT4fRpc.JStr(TT4fRpc.FileUri(TPath.Combine(Work, 'HostA.pas'))) + '}'),      // 13
    TT4fLspReq.Req(M_INACT, DocParams + '}')], []);                                                                                   // 14
  try
    Assert.AreEqual('file|12-13', ReplyText(R, 11), 'L1: the unit route greys HostA''s NEVER_DEF body (control)');  // dl:ok magic-literal@4d9d -- JSON-RPC id of the scripted request
    Assert.AreEqual('host|2-3', ReplyText(R, 12), 'L2: ppi.inc under HostB greys the PPI_ON body');  // dl:ok magic-literal@9ea9 -- JSON-RPC id of the scripted request
    Assert.AreEqual('host|4-5', ReplyText(R, 13), 'L3: ppi.inc under HostA greys the ELSE body');  // dl:ok magic-literal@a498 -- JSON-RPC id of the scripted request
    Assert.AreEqual('hosts-intersect|', ReplyText(R, 14), 'L4: hosts disagree -> no line is greyed');  // dl:ok magic-literal@16cd -- JSON-RPC id of the scripted request
  finally
    R.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169PpIncLspTest);

end.
