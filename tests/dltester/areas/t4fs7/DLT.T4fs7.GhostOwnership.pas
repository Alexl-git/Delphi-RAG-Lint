unit DLT.T4fs7.GhostOwnership;

/// <summary>Twin of run_ghost_ownership.ps1: `ghost-recover` restores a ghost overlay only while the file STILL carries the last-write timestamp the overlay left (journal `ovlft=`): an overlay still ours is restored and the journal cleared; a user save of the very same buffer (same bytes, different stamp) and a later edit survive and the original is kept; a journal without the token keeps the legacy restore.</summary>
/// <remarks>Same 7 checks as the runner (1:1). Each case is a scratch tree with U.pas, _D-RAG\U.pas.ghost-orig and a hand-written U.pas.ghost-journal whose ovlft is the file's real FILETIME (read with GetFileTime) or one second less; `ghost-recover <dir>` is spawned on it. The live ghost-check path (a compile and a racing writer) is not covered, as in the runner. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ghost_ownership.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7GhostOwnershipTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GhostOwnershipCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common;

const
  GhOrig = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  GhBuffer = 'unit U;'#13#10'interface'#13#10'// unsaved edit'#13#10'implementation'#13#10'end.'#13#10;
  GhLater = 'unit U;'#13#10'interface'#13#10'// typed after the crash'#13#10'implementation'#13#10'end.'#13#10;
  GhOneSecond = 10_000_000;  // one second in FILETIME 100 ns ticks, as the runner's ft - 10000000

function GhFileTime(const pPath: string): Int64;
begin
  Result:= 0;
  var H: THandle:= CreateFile(PChar(pPath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  try
    var Ft: TFileTime;
    if GetFileTime(H, nil, nil, @Ft) then
      Result:= (Int64(Ft.dwHighDateTime) shl 32) or Ft.dwLowDateTime;  // dl:ok magic-literal@c115 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  finally
    CloseHandle(H);
  end;
end;

function GhCase(pFx: TC4Fx; const pName, pUnitContent: string; pStampMatches, pToken: Boolean): string;  // dl:ok boolean-flag-parameter@9442 -- REVIEWED 2026-12-08 DTEST4F: test helper mirroring one runner function switch; splitting it would duplicate the session script
begin
  pFx.Put(pName + '\_D-RAG\U.pas.ghost-orig', GhOrig);
  pFx.Put(pName + '\U.pas', pUnitContent);
  var UnitPath: string:= pFx.P(pName + '\U.pas');
  var BakPath: string:= pFx.P(pName + '\_D-RAG\U.pas.ghost-orig');
  var Ft: Int64:= GhFileTime(UnitPath);
  if not pStampMatches then
    Ft:= Ft - GhOneSecond;
  var J: string:= 'unit=' + UnitPath + #13#10'orig=' + BakPath + #13#10'mtime=45000.5'#13#10'ft=' + IntToStr(GhFileTime(BakPath)) + #13#10;
  if pToken then
    J:= J + 'ovlft=' + IntToStr(Ft) + #13#10;
  pFx.Put(pName + '\_D-RAG\U.pas.ghost-journal', J);
  Result:= pFx.P(pName);
end;

function GhRead(pFx: TC4Fx; const pName: string): string;
begin
  Result:= TFile.ReadAllText(pFx.P(pName + '\U.pas'), TEncoding.ASCII);
end;

procedure TDLT4fs7GhostOwnershipTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-ghost');
  try
    TT3.Go(Fx, ['ghost-recover', GhCase(Fx, 'mine', GhBuffer, True, True)]);
    FRec.Add('overlay owned by us is restored to the original', GhRead(Fx, 'mine') = GhOrig);
    FRec.Add('journal cleared after a real restore', not TFile.Exists(Fx.P('mine\_D-RAG\U.pas.ghost-journal')));
    var Out2: string:= TT3.Go(Fx, ['ghost-recover', GhCase(Fx, 'saved-same-bytes', GhBuffer, False, True)]).Both;
    FRec.Add('the user save SURVIVES (file not reverted to the original)', GhRead(Fx, 'saved-same-bytes') = GhBuffer, 'this is the exact data-loss report');
    FRec.Add('it says out loud that it skipped', TRegEx.IsMatch(Out2, 'SKIP', [roIgnoreCase]), 'out=' + Out2);
    FRec.Add('the pre-overlay original is kept, not thrown away', TFile.Exists(Fx.P('saved-same-bytes\_D-RAG\U.pas.ghost-orig')));
    TT3.Go(Fx, ['ghost-recover', GhCase(Fx, 'later-edit', GhLater, False, True)]);
    FRec.Add('a later edit SURVIVES', GhRead(Fx, 'later-edit') = GhLater);
    TT3.Go(Fx, ['ghost-recover', GhCase(Fx, 'no-token', GhBuffer, True, False)]);
    FRec.Add('tokenless journal keeps the legacy restore behaviour', GhRead(Fx, 'no-token') = GhOrig);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7GhostOwnershipTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7GhostOwnershipTest.T1GhostOwnershipCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GhostOwnershipCheck', ['overlay owned by us is restored to the original',
    'journal cleared after a real restore',
    'the user save SURVIVES (file not reverted to the original)',
    'it says out loud that it skipped',
    'the pre-overlay original is kept, not thrown away',
    'a later edit SURVIVES',
    'tokenless journal keeps the legacy restore behaviour']);
  TDUnitX.RegisterTestFixture(TDLT4fs7GhostOwnershipTest);

end.