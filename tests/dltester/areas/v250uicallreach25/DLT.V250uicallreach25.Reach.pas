unit DLT.V250uicallreach25.Reach;

/// <summary>ui-call-in-console-or-service, 2.5 UICALLREACH25 (owner ruling 2026-12-23, FPJUDGE25 0/4): the rule
/// fires only where the index call graph PROVES a VCL UI call reachable from the main block of a console program or
/// from a method of a TService descendant; an unresolved edge does not count (fail-closed); the message names the
/// entry point and one path ending in the UI call.</summary>
/// <remarks>
/// Fixture tests\fixtures\v250-uicallreach25: "mixed" holds a console program ConProg and a GUI program GuiProg that
/// share UShared; "svc" holds a service program whose TMySvc.ServiceExecute calls UShared.AskUser. Marked lines:
/// "// FIRE" (the index walk reports it), "// DIRECT" (the per-file part: a dialog written in the main block),
/// "// QUIET" (never reported). Before 2.5 a source-text pass reported ConProg's "P:= AskLater" (a procedure value,
/// no call) and the per-file part reported the dialog inside the never-called NeverCalled; Frm.ShowModal was no UI
/// call; the messages named no entry point and did not end in the UI call. 13 checks, all runs happen in the set-up.
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Checks of the proven-reachability host rule.</summary>
  [TestFixture]
  [Category('v250uicallreach25')]
  TDLTV250UiCallReachTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes both fixture folders and runs every lint once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure UiCallReachCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T2i1.Common;

const
  HostRule = 'ui-call-in-console-or-service';
  FixRel   = 'tests\fixtures\v250-uicallreach25';
  WantFire   = 2;  // ConProg AskUser, EditIt
  WantDirect = 1;  // ConProg ShowMessage('direct')
  WantQuiet  = 4;  // ConProg NeverCalled, P:= AskLater; GuiProg GuiOnly, AskUser

{ "file:line rule" texts of the lines of the .pas / .dpr files of pDir that carry "// pMark ". }
function MarkedSites(const pDir, pMark: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pDir, '*.*') do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext <> '.pas') and (Ext <> '.dpr') then
      Continue;
    var Lines: TArray<string>:= TFile.ReadAllLines(F, TEncoding.ASCII);
    for var N: Integer:= 0 to High(Lines) do
      if Lines[N].Contains('// ' + pMark + ' ') then
        Result:= Result + [TPath.GetFileName(F) + ':' + IntToStr(N + 1) + ' ' + HostRule];
  end;
end;

{ 1-based line of the first line of pPath that contains pText; 0 when none. }
function LineOf(const pPath, pText: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath, TEncoding.ASCII);
  for var N: Integer:= 0 to High(Lines) do
    if Lines[N].Contains(pText) then
      Exit(N + 1);
end;

{ Message of the first HostRule finding at pFile:pLine in a lint --json output; '' when there is none. }
function MsgAt(const pOut, pFile: string; pLine: Integer): string;
begin
  Result:= '';
  var B: Integer:= pOut.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if SameText(C4Str(V, 'rule'), HostRule) and SameText(TPath.GetFileName(C4Str(V, 'file_path')), pFile) and
          (C4Int(V, 'start_line') = pLine) then
          Exit(C4Str(V, 'message'));
  finally
    J.Free;
  end;
end;

function SameSet(const pA, pB: TArray<string>): Boolean;
begin
  Result:= TT2i.Join(TT2i.Sorted(pA)) = TT2i.Join(TT2i.Sorted(pB));
end;

{ The members of pWant that pGot lacks plus the members of pGot that pWant lacks, for a failure detail. }
function Diff(const pWant, pGot: TArray<string>): string;
begin
  Result:= 'missing [' + TT2i.Join(TT2i.Minus(pWant, pGot)) + '] extra [' + TT2i.Join(TT2i.Minus(pGot, pWant)) + ']';
end;

procedure TDLTV250UiCallReachTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250uicallreach25');
  try
    Fx.CopyFixture(FixRel);
    for var K: string in ['mixed', 'svc'] do
      Fx.Index(Fx.P(K), Fx.P(K + '.sqlite'));

    { mixed: a console program and a GUI program over one shared unit }
    var Db: string:= Fx.P('mixed.sqlite');
    FRec.Add('m:db', TFile.Exists(Db), 'no index for the mixed fixture');
    var Fire: TArray<string>:= MarkedSites(Fx.P('mixed'), 'FIRE');
    var Direct: TArray<string>:= MarkedSites(Fx.P('mixed'), 'DIRECT');
    var Quiet: TArray<string>:= MarkedSites(Fx.P('mixed'), 'QUIET');
    FRec.Add('m:marks', (Length(Fire) = WantFire) and (Length(Direct) = WantDirect) and (Length(Quiet) = WantQuiet),
      Format('fixture markers: fire %d direct %d quiet %d (want %d/%d/%d)',
      [Length(Fire), Length(Direct), Length(Quiet), WantFire, WantDirect, WantQuiet]));
    var Out: string:= TT2i.Eng(Fx, ['lint-all', '--db', Db, '--rule', HostRule, '--json']).StdOut;
    var Got: TArray<string>:= TT2i.OfRule(TT2i.FoundOf(Out), HostRule);
    FRec.Add('m:exact', SameSet(Got, Fire + Direct), 'lint-all: ' + Diff(Fire + Direct, Got));
    var Leak: TArray<string>:= nil;
    for var Q: string in Quiet do
      if TT2i.Has(Got, Q) then
        Leak:= Leak + [Q];
    FRec.Add('m:quiet', Length(Leak) = 0, 'unproven sites reported: ' + TT2i.Join(Leak));
    var Con: string:= Fx.P('mixed\ConProg.dpr');
    FRec.Add('m:procvar', not TT2i.Has(Got, 'ConProg.dpr:' + IntToStr(LineOf(Con, 'P:= AskLater')) + ' ' + HostRule),
      'a procedure value (no call edge) is not a proven path');
    FRec.Add('m:never', not TT2i.Has(Got, 'ConProg.dpr:' + IntToStr(LineOf(Con, 'never called')) + ' ' + HostRule),
      'a dialog in a program routine that nothing calls is reported');
    var MAsk: string:= MsgAt(Out, 'ConProg.dpr', LineOf(Con, 'AskUser;'));
    FRec.Add('m:msg-ask', MAsk.Contains('reachable from the main block of console program ConProg') and
      MAsk.Contains('ConProg -> UShared.AskUser -> ShowMessage'), 'message: ' + MAsk);
    var MModal: string:= MsgAt(Out, 'ConProg.dpr', LineOf(Con, 'EditIt;'));
    FRec.Add('m:msg-modal', MModal.Contains('ConProg -> UForms.EditIt -> Frm.ShowModal'), 'message: ' + MModal);
    FRec.Add('m:gui', (Length(TT2i.WithPrefix(Got, 'GuiProg.dpr:')) = 0) and (Length(TT2i.WithPrefix(Got, 'UShared.pas:')) = 0),
      'GUI program / shared unit sites: ' + TT2i.Join(Got));
    // the per-file part without an index: only the dialog written in the main block is proven
    var Lone: TArray<string>:= TT2i.OfRule(TT2i.FoundOf(TT2i.Eng(Fx, ['lint', Con, '--json']).StdOut), HostRule);
    FRec.Add('m:file', SameSet(Lone, Direct), 'lint ConProg.dpr (no --db): ' + Diff(Direct, Lone));

    { svc: a TService method reaches a dialog of the shared unit }
    Db:= Fx.P('svc.sqlite');
    FRec.Add('s:db', TFile.Exists(Db), 'no index for the svc fixture');
    Out:= TT2i.Eng(Fx, ['lint-all', '--db', Db, '--rule', HostRule, '--json']).StdOut;
    Got:= TT2i.OfRule(TT2i.FoundOf(Out), HostRule);
    Fire:= MarkedSites(Fx.P('svc'), 'FIRE');
    FRec.Add('s:exact', (Length(Fire) = 1) and SameSet(Got, Fire), 'lint-all: ' + Diff(Fire, Got));
    var Svc: string:= Fx.P('svc\USvcMain.pas');
    var MSvc: string:= MsgAt(Out, 'USvcMain.pas', LineOf(Svc, 'AskUser;'));
    FRec.Add('s:msg', MSvc.Contains('reachable from service method TMySvc.ServiceExecute') and
      MSvc.Contains('TMySvc.ServiceExecute -> UShared.AskUser -> ShowMessage'), 'message: ' + MSvc);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250UiCallReachTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250UiCallReachTest.UiCallReachCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('UiCallReachCheck', ['m:db', 'm:marks', 'm:exact', 'm:quiet', 'm:procvar', 'm:never', 'm:msg-ask',
    'm:msg-modal', 'm:gui', 'm:file', 's:db', 's:exact', 's:msg']);
  TDUnitX.RegisterTestFixture(TDLTV250UiCallReachTest);

end.