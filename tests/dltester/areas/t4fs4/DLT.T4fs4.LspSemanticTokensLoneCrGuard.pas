unit DLT.T4fs4.LspSemanticTokensLoneCrGuard;

/// <summary>Twin of run_lsp_semantic_tokens_lone_cr_guard.ps1 (LSP backlog C16): semantic tokens must sit on the line / column an LSP client
/// counts (CR, LF and CRLF are each a line end). The same program written with lone-CR line ends (L1..L5 after the first two CRLFs) and with
/// CRLF line ends yields the IDENTICAL decoded token list (positive control: tokens exist) and `begin` is on line 6. Before the fix every token
/// after a lone CR landed one line too high per lone CR.</summary>
/// <remarks>5 tests, 1:1 with the runner's Check lines. Two scripted `lsp --db` sessions on two scratch fixtures written as bytes; decoded as
/// line:col:len:type with 1-based lines. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_semantic_tokens_lone_cr_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspSemanticTokensLoneCrGuardTest = class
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
    procedure T1LspSemanticTokensLoneCrGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_BYTES = 'fixture holds lone CRs (bytes)';
  ID_CRLF1 = 'CRLF control: tokens are produced';
  ID_CRLF2 = 'CRLF control: begin keyword on line 6';
  ID_CR1 = 'lone-CR file: begin keyword on line 6';
  ID_CR2 = 'lone-CR file: token list identical to the CRLF file';
  ID_SEM = 11;
  TOK_FIELDS = 5;
  MIN_TOKENS = 5;
  CR = #13;
  CRLF = #13#10;

/// <summary>The runners' WriteFixture: line i followed by separator pSeps[i].</summary>
function WriteFixture(pFx: TC4Fx; const pDir: string; const pSeps: TArray<string>): string;
begin
  var Lines: TArray<string>:= ['unit uCr;', 'interface', 'procedure P;', 'implementation', 'procedure P;', 'begin', 'end;', 'end.'];
  var Text: string:= '';
  for var I: Integer:= 0 to High(Lines) do  // dl:ok index-possibly-out-of-range@e9c0 -- REVIEWED 2026-12-08 DTEST4F: the index comes from the fixture lines the same routine just located
    Text:= Text + Lines[I] + pSeps[I];
  TDirectory.CreateDirectory(pFx.P(pDir));
  Result:= pFx.P(pDir + '\uCr.pas');
  TFile.WriteAllBytes(Result, TEncoding.ASCII.GetBytes(Text));
end;

/// <summary>The runners' LspTokens + Decode: one session, the id 11 result decoded to `line:col:len:type` entries (1-based line), joined with ' '.</summary>
function Tokens(pFx: TC4Fx; const pFile, pDb: string; out pCount: Integer): string;
begin
  var Uri: string:= TS4.Uri(pFile);
  var Stdin: string:= TS4.Hdr + TT4fRpc.Frame(TT4fRpc.Msg(ID_SEM, 'textDocument/semanticTokens/full', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')) + TS4.Tail(2);
  var R: TT4fRpcResult:= TS4.Lsp(pFx, ['--db', TT4fDb.Guard(pDb)], Stdin);
  try
    Result:= '';
    pCount:= 0;
    var V: TJSONValue:= R.ResultOf(ID_SEM);
    if V is not TJSONObject then
      Exit;
    var Data: TJSONArray:= TJSONObject(V).GetValue<TJSONArray>('data', nil);
    if Data = nil then
      Exit;
    var Ln: Integer:= 0;
    var Col: Integer:= 0;
    var K: Integer:= 0;
    while K + TOK_FIELDS - 1 < Data.Count do
    begin
      var Dl: Integer:= Data.Items[K].GetValue<Integer>;
      if Dl <> 0 then
        Col:= 0;
      Inc(Ln, Dl);
      Inc(Col, Data.Items[K + 1].GetValue<Integer>);
      Result:= Result + (if Result = '' then '' else ' ') + Format('%d:%d:%d:%d', [Ln + 1, Col, Data.Items[K + 2].GetValue<Integer>, Data.Items[K + 3].GetValue<Integer>]);
      Inc(pCount);
      Inc(K, TOK_FIELDS);
    end;
  finally
    R.Free;
  end;
end;

/// <summary>Number of space-separated entries that start with pPrefix.</summary>
function CountLike(const pList, pPrefix: string): Integer;
begin
  Result:= 0;
  for var S: string in pList.Split([' ']) do
    if S.StartsWith(pPrefix) then
      Inc(Result);
end;

procedure TDLT4fs4LspSemanticTokensLoneCrGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4cr');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    var FCr: string:= WriteFixture(Fx, 'cr', [CRLF, CRLF, CR, CR, CR, CRLF, CRLF, CRLF]);
    var FCrlf: string:= WriteFixture(Fx, 'crlf', [CRLF, CRLF, CRLF, CRLF, CRLF, CRLF, CRLF, CRLF]);
    var Raw: TBytes:= TFile.ReadAllBytes(FCr);
    var Lone: Integer:= 0;
    for var I: Integer:= 0 to Length(Raw) - 2 do
      if (Raw[I] = 13) and (Raw[I + 1] <> 10) then  // dl:ok magic-literal@8dd8 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        Inc(Lone);
    FRec.Add(ID_BYTES, Lone = 3);  // dl:ok magic-literal@7c85 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var DbCr: string:= Fx.P('cr.sqlite');
    var DbCrlf: string:= Fx.P('crlf.sqlite');
    TS2.Index(Fx, Fx.P('cr'), DbCr);
    TS2.Index(Fx, Fx.P('crlf'), DbCrlf);
    var NA, NB: Integer;
    var A: string:= Tokens(Fx, FCr, DbCr, NA);
    var B: string:= Tokens(Fx, FCrlf, DbCrlf, NB);
    FRec.Add(ID_CRLF1, NB > MIN_TOKENS, 'n=' + IntToStr(NB));
    FRec.Add(ID_CRLF2, CountLike(B, '6:0:5:') = 1, B);
    FRec.Add(ID_CR1, CountLike(A, '6:0:5:') = 1, A);
    FRec.Add(ID_CR2, A = B, 'cr=[' + A + '] crlf=[' + B + ']');
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspSemanticTokensLoneCrGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspSemanticTokensLoneCrGuardTest.T1LspSemanticTokensLoneCrGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspSemanticTokensLoneCrGuardCheck', [ID_BYTES, ID_CRLF1, ID_CRLF2, ID_CR1, ID_CR2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspSemanticTokensLoneCrGuardTest);

end.