unit DLT.T4fs3.LspInlayHintGuard;

/// <summary>Twin of run_lsp_inlay_hint_guard.ps1 (B6): `textDocument/inlayHint` advertises its provider and answers parameter-name hints ('pA:' / 'pB:' for `Add(1, 2)`, kind 2, paddingRight, at each argument's column), stays silent for an overloaded call and a wrong argument count, strips `const [ref]` to the parameter names, honours the request range (one line, the last call line, a range without calls = []), answers [] for an unknown file, and treats an explicit --db as the WHOLE universe (a defaults library for ANOTHER platform that also declares `Add` must not join it).</summary>
/// <remarks>Same 15 checks as the runner (1:1). The runner was listed as realdb-blocked by a keyword match: its defaults file names a scratch library DB it builds itself (DRAGLINT_CONTEXT_DEFAULTS, Win32 library while the active platform is Win64), not the real library. Five scripted LSP sessions (spawned private engine, stdin from a file) on a scratch fixture DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_inlay_hint_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspInlayHintGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspInlayHintCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  Src =
    'unit uHints;'#10#10'interface'#10#10'procedure Add(const pA, pB: Integer);'#10'procedure Ref(const [ref] pR: Integer; pS: Integer);'#10'procedure Dup(pX: Integer); overload;'#10 +
    'procedure Dup(pX, pY: Integer); overload;'#10'procedure Driver;'#10#10'implementation'#10#10'procedure Add(const pA, pB: Integer);'#10'begin'#10'end;'#10#10 +
    'procedure Ref(const [ref] pR: Integer; pS: Integer);'#10'begin'#10'end;'#10#10'procedure Dup(pX: Integer);'#10'begin'#10'end;'#10#10'procedure Dup(pX, pY: Integer);'#10'begin'#10'end;'#10#10 +
    'procedure Driver;'#10'begin'#10'  Add(1, 2);'#10'  Dup(7);'#10'  Add(3);'#10'  Ref(5, 6);'#10'end;'#10#10'end.'#10;
  LibSrc = 'unit uLibAdd;'#13#10'interface'#13#10'procedure Add(pOther: Integer);'#13#10'implementation'#13#10'procedure Add(pOther: Integer);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  HintId = 11;

/// <summary>One inlayHint session over the lines pFrom..pTo of pUri.</summary>
function Hints(pFx: TC4Fx; const pUri: string; pFrom, pTo: Integer): TT4fRpcResult;
begin
  Result:= TT4s1.Lsp(pFx, [TT4fLspReq.Req('textDocument/inlayHint', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '},"range":{"start":{"line":' + IntToStr(pFrom) +
    ',"character":0},"end":{"line":' + IntToStr(pTo) + ',"character":0}}}')]);
end;

/// <summary>The hints of the answer, as a list.</summary>
function Items(pR: TT4fRpcResult): TArray<TJSONValue>;
begin
  Result:= TT4s3.Elems(pR.ResultOf(HintId));
end;

/// <summary>The hints of pItems on line pLn (optionally at column pCol; pCol &lt; 0 = any).</summary>
function HintsOn(const pItems: TArray<TJSONValue>; pLn, pCol: Integer): TArray<TJSONValue>;
begin
  Result:= nil;
  for var V: TJSONValue in pItems do
    if (TT4s1.Str(V, 'position.line') = IntToStr(pLn)) and ((pCol < 0) or (TT4s1.Str(V, 'position.character') = IntToStr(pCol))) then
      Result:= Result + [V];
end;

procedure TDLT4fs3LspInlayHintGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-inlay');
  try
    Fx.Put('src\uHints.pas', Src);
    TT4s1.Idx(Fx, Fx.P('src'), '');
    // S5: a defaults file whose WIN32 library declares a second `Add` (the active Win64 platform must not leak from it)
    Fx.Put('lib\uLibAdd.pas', LibSrc);
    var LibDb: string:= Fx.P('defaults-lib.sqlite');
    TT4s1.Idx(Fx, Fx.P('lib'), LibDb);
    Fx.Put('defaults.json', '{"schema":1,"platform":"Win64","libraries":{"Win32":{"libraryDb":' + TT4fRpc.JStr(LibDb) + '}}}');
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(Fx.P('defaults.json')));
    try
      FRec.Add('S5: defaults library built', TFile.Exists(LibDb));
      FRec.Add('fixture indexed', TFile.Exists(Fx.Db));
      var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uHints.pas'));
      var Total: Integer:= TT4s3.LineCount(Src);
      var R: TT4fRpcResult:= Hints(Fx, Uri, 0, Total);
      try
        FRec.Add('initialize advertises inlayHintProvider = true', TT4s1.Str(R.ResultOf(1), 'capabilities.inlayHintProvider') = 'true');
        FRec.Add('the method answered (not -32601)', R.ResultOf(HintId) is TJSONArray, 'error=' + TT4s3.ErrText(R, HintId));
        if R.ResultOf(HintId) is not TJSONArray then
          Exit;
        var All: TArray<TJSONValue>:= Items(R);
        var AddLn: Integer:= TT4s3.LineRx(Src, '^\s*Add\(1, 2\);');
        var DupLn: Integer:= TT4s3.LineRx(Src, '^\s*Dup\(7\);');
        var BadLn: Integer:= TT4s3.LineRx(Src, '^\s*Add\(3\);');
        var RefLn: Integer:= TT4s3.LineRx(Src, '^\s*Ref\(5, 6\);');
        var C1: Integer:= TT4s1.LineAt(Src, AddLn).IndexOf('1');
        var C2: Integer:= TT4s1.LineAt(Src, AddLn).IndexOf('2');
        FRec.Add('exactly four hints in the whole file', Length(All) = 4, 'got=' + IntToStr(Length(All)));  // dl:ok magic-literal@b4d5 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        var H1: TArray<TJSONValue>:= HintsOn(All, AddLn, C1);
        var H2: TArray<TJSONValue>:= HintsOn(All, AddLn, C2);
        FRec.Add('hint ''pA:'' at the first argument (' + IntToStr(AddLn) + ',' + IntToStr(C1) + ')', (Length(H1) > 0) and (TT4s1.Str(H1[0], 'label') = 'pA:'));
        FRec.Add('hint ''pB:'' at the second argument (' + IntToStr(AddLn) + ',' + IntToStr(C2) + ')', (Length(H2) > 0) and (TT4s1.Str(H2[0], 'label') = 'pB:'));
        var Ok1: Boolean:= (Length(H1) > 0) and (TT4s1.Str(H1[0], 'kind') = '2') and (TT4s1.Str(H1[0], 'paddingRight') = 'true');
        var Ok2: Boolean:= (Length(H2) > 0) and (TT4s1.Str(H2[0], 'kind') = '2') and (TT4s1.Str(H2[0], 'paddingRight') = 'true');
        FRec.Add('hints are kind 2 (Parameter) with paddingRight true', Ok1 and Ok2);
        FRec.Add('overloaded Dup gives no hint', Length(HintsOn(All, DupLn, -1)) = 0);
        FRec.Add('wrong argument count gives no hint', Length(HintsOn(All, BadLn, -1)) = 0);
        var Rr: TArray<TJSONValue>:= HintsOn(All, RefLn, -1);
        var Labels: string:= '';
        if Length(Rr) = 2 then
          Labels:= (if StrToIntDef(TT4s1.Str(Rr[0], 'position.character'), 0) < StrToIntDef(TT4s1.Str(Rr[1], 'position.character'), 0) then
            TT4s1.Str(Rr[0], 'label') + ',' + TT4s1.Str(Rr[1], 'label') else TT4s1.Str(Rr[1], 'label') + ',' + TT4s1.Str(Rr[0], 'label'));
        FRec.Add('S4: ''const [ref] pR'' is stripped to pR and pS (labels pR:, pS:)', Labels = 'pR:,pS:', 'got=' + TT4s3.Join(Rr, 'label'));
      finally
        R.Free;
      end;
      // S3: a viewport request answers exactly the hints inside its range
      var Rs: TT4fRpcResult:= Hints(Fx, Uri, TT4s3.LineRx(Src, '^\s*Add\(1, 2\);'), TT4s3.LineRx(Src, '^\s*Add\(1, 2\);') + 1);
      try
        var Hs: TArray<TJSONValue>:= Items(Rs);
        FRec.Add('S3: a one-line range answers only that line (the two Add hints)', (Length(Hs) = 2) and (Length(HintsOn(Hs, TT4s3.LineRx(Src, '^\s*Add\(1, 2\);'), -1)) = 2),
          'got=' + IntToStr(Length(Hs)));
      finally
        Rs.Free;
      end;
      var RefLn2: Integer:= TT4s3.LineRx(Src, '^\s*Ref\(5, 6\);');
      var Rs2: TT4fRpcResult:= Hints(Fx, Uri, RefLn2, RefLn2 + 1);
      try
        FRec.Add('S3: a range on the LAST call line still answers its hints', Length(Items(Rs2)) = 2, 'got=' + IntToStr(Length(Items(Rs2))));
      finally
        Rs2.Free;
      end;
      var R2: TT4fRpcResult:= Hints(Fx, Uri, 0, TT4s3.LineRx(Src, '^implementation') - 1);
      try
        FRec.Add('a range with no call answers []', (R2.ResultOf(HintId) is TJSONArray) and (Length(Items(R2)) = 0) and (R2.ErrorOf(HintId) = nil));
      finally
        R2.Free;
      end;
      var R3: TT4fRpcResult:= Hints(Fx, 'file:///c%3A/no/such/dir/Nope.pas', 0, 10);
      try
        FRec.Add('unknown URI answers [] (not an error)', (R3.ResultOf(HintId) is TJSONArray) and (Length(Items(R3)) = 0) and (R3.ErrorOf(HintId) = nil));
      finally
        R3.Free;
      end;
    finally
      SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspInlayHintGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspInlayHintGuardTest.T1LspInlayHintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspInlayHintCheck', ['S5: defaults library built', 'fixture indexed', 'initialize advertises inlayHintProvider = true', 'the method answered (not -32601)',
    'exactly four hints in the whole file', 'hint ''pA:'' at the first argument (30,6)', 'hint ''pB:'' at the second argument (30,9)',
    'hints are kind 2 (Parameter) with paddingRight true', 'overloaded Dup gives no hint', 'wrong argument count gives no hint',
    'S4: ''const [ref] pR'' is stripped to pR and pS (labels pR:, pS:)', 'S3: a one-line range answers only that line (the two Add hints)',
    'S3: a range on the LAST call line still answers its hints', 'a range with no call answers []', 'unknown URI answers [] (not an error)']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspInlayHintGuardTest);

end.
