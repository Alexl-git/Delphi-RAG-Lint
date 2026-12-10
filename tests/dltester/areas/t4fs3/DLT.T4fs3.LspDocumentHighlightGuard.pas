unit DLT.T4fs3.LspDocumentHighlightGuard;

/// <summary>Twin of run_lsp_document_highlight_guard.ps1: `textDocument/documentHighlight` advertises its provider, highlights the declaration and both calls of Helper (kind 1, this file only, not the decoy Helper2) from the declaration AND from a call, and answers [] (never an error) for whitespace and for a file the index does not hold.</summary>
/// <remarks>Same 13 checks as the runner (1:1; the per-request loop over ids 11 / 12 is unrolled). One scripted session (ids 11..14) against a spawned private engine on a scratch fixture DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_document_highlight_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspDocumentHighlightGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the session once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspDocumentHighlightCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Src =
    'unit uHL;'#10#10'interface'#10#10'procedure Helper;'#10'procedure Helper2;'#10'procedure Driver;'#10#10'implementation'#10#10'procedure Helper;'#10'begin'#10'end;'#10#10 +
    'procedure Helper2;'#10'begin'#10'end;'#10#10'procedure Driver;'#10'begin'#10'  Helper;'#10'  Helper2;'#10'  Helper;'#10'end;'#10#10'end.'#10;
  Other =
    'unit uOther;'#10#10'interface'#10#10'procedure UseIt;'#10#10'implementation'#10#10'uses'#10'  uHL;'#10#10'procedure UseIt;'#10'begin'#10'  Helper;'#10'end;'#10#10'end.'#10;
  Loose = 'unit loose;'#10'interface'#10'procedure Z;'#10'implementation'#10'procedure Z;'#10'begin'#10'end;'#10'end.'#10;
  IdDecl = 11;
  IdCall = 12;
  IdWhite = 13;
  IdLoose = 14;

/// <summary>The highlight-answer lines of request pId as a 0-based start-line list, plus the non-kind-1 count and the answer size.</summary>
procedure Hits(pR: TT4fRpcResult; pId: Integer; pLines: TList<Integer>; out pBadKind, pCount: Integer);
begin
  pBadKind:= 0;
  pCount:= 0;
  if pR.ResultOf(pId) is TJSONArray then
    for var V: TJSONValue in TJSONArray(pR.ResultOf(pId)) do
    begin
      Inc(pCount);
      pLines.Add(StrToIntDef(TT4s1.Str(V, 'range.start.line'), -1));
      if TT4s1.Str(V, 'kind') <> '1' then
        Inc(pBadKind);
    end;
end;

procedure TDLT4fs3LspDocumentHighlightGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-dhl');
  var Ls: TList<Integer>:= TList<Integer>.Create;
  try
    Fx.Put('src\uHL.pas', Src);
    Fx.Put('src\uOther.pas', Other);
    Fx.Put('loose.pas', Loose);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uHL.pas'));
    var LUri: string:= TT4fRpc.FileUri(Fx.P('loose.pas'));
    var LDecl: Integer:= TT4s1.Line0(Src, 'procedure Helper;');
    var LH2: Integer:= TT4s1.Line0(Src, '  Helper2;');
    var LCall1: Integer:= TT4s1.Line0(Src, '  Helper;');
    var LCall2: Integer:= -1;
    var Lines: TArray<string>:= Src.Replace(#13#10, #10).Split([#10]);
    for var I: Integer:= LCall1 + 1 to High(Lines) do
      if Lines[I] = '  Helper;' then
      begin
        LCall2:= I;
        Break;
      end;
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [
      TT4fLspReq.Req('textDocument/documentHighlight', TT4fRpc.PosParams(Uri, LDecl, 11)),  // dl:ok magic-literal@bb32 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      TT4fLspReq.Req('textDocument/documentHighlight', TT4fRpc.PosParams(Uri, LCall1, 4)),  // dl:ok magic-literal@ba2a -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      TT4fLspReq.Req('textDocument/documentHighlight', TT4fRpc.PosParams(Uri, 1, 0)),
      TT4fLspReq.Req('textDocument/documentHighlight', TT4fRpc.PosParams(LUri, 2, 5))]);  // dl:ok magic-literal@42e7 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    try
      FRec.Add('initialize advertises documentHighlightProvider', TT4s1.Str(R.ResultOf(1), 'capabilities.documentHighlightProvider') = 'true');
      FRec.Add('documentHighlight answered (not -32601)', R.ResultOf(IdDecl) <> nil, 'error=' + (if R.ErrorOf(IdDecl) <> nil then R.ErrorOf(IdDecl).ToString else ''));
      if R.ResultOf(IdDecl) = nil then
        Exit;
      for var Id: Integer:= IdDecl to IdCall do
      begin
        Ls.Clear;
        var Bad, Cnt: Integer;
        Hits(R, Id, Ls, Bad, Cnt);
        var Ln: string:= 'request ' + IntToStr(Id) + ': ';
        FRec.Add(Ln + 'highlights include the declaration and both calls', Ls.Contains(LDecl) and Ls.Contains(LCall1) and Ls.Contains(LCall2));
        FRec.Add(Ln + 'the decoy Helper2 line is not highlighted', not Ls.Contains(LH2));
        FRec.Add(Ln + 'every highlight is kind 1 and the answer is not just the whole file', (Bad = 0) and (Cnt < Length(Lines) / 2), 'count=' + IntToStr(Cnt));
        var Stray: Integer:= 0;
        for var L: Integer in Ls do
          if (L < 0) or (L > High(Lines)) or not TRegEx.IsMatch(Lines[L], '(?<![A-Za-z0-9_])Helper(?![A-Za-z0-9_])') then
            Inc(Stray);
        FRec.Add(Ln + 'every highlight sits on a line that names Helper in THIS file (uOther''s call is not mixed in)', Stray = 0);
      end;
      Ls.Clear;
      var B, C: Integer;
      Hits(R, IdWhite, Ls, B, C);
      FRec.Add('whitespace -> []', (R.ResultOf(IdWhite) is TJSONArray) and (C = 0) and (R.ErrorOf(IdWhite) = nil));
      Hits(R, IdLoose, Ls, B, C);
      FRec.Add('unindexed file -> []', (R.ResultOf(IdLoose) is TJSONArray) and (C = 0) and (R.ErrorOf(IdLoose) = nil));
    finally
      R.Free;
    end;
  finally
    Ls.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspDocumentHighlightGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspDocumentHighlightGuardTest.T1LspDocumentHighlightCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspDocumentHighlightCheck', ['fixture indexed', 'initialize advertises documentHighlightProvider', 'documentHighlight answered (not -32601)',
    'request 11: highlights include the declaration and both calls', 'request 11: the decoy Helper2 line is not highlighted',
    'request 11: every highlight is kind 1 and the answer is not just the whole file',
    'request 11: every highlight sits on a line that names Helper in THIS file (uOther''s call is not mixed in)',
    'request 12: highlights include the declaration and both calls', 'request 12: the decoy Helper2 line is not highlighted',
    'request 12: every highlight is kind 1 and the answer is not just the whole file',
    'request 12: every highlight sits on a line that names Helper in THIS file (uOther''s call is not mixed in)',
    'whitespace -> []', 'unindexed file -> []']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspDocumentHighlightGuardTest);

end.
