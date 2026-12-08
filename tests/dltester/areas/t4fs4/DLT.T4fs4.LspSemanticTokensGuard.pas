unit DLT.T4fs4.LspSemanticTokensGuard;

/// <summary>Twin of run_lsp_semantic_tokens_guard.ps1 (B5): `textDocument/semanticTokens/full` is answered, initialize advertises
/// semanticTokensProvider with full = true and the legend in the EXACT order, and the decoded `data` (LSP relative 5-tuples) has a keyword
/// token at (0,0) len 4, a comment, a string of len 5, a number of len 2, a class token with the declaration bit, a method token, no negative
/// delta, no overlap, a two-line { } comment split per line, the declared name after a multi-line comment continuation (S5), and an unknown file
/// answers {data: []}. A ~20k-line unit must still return tokens and finish under 6000 ms (a regression budget).</summary>
/// <remarks>19 tests, 1:1 with the runner's Check lines. Two scripted `lsp --db` sessions (the second timed by the process wall time, as the
/// runner's stopwatch around Start-Process -Wait). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_semantic_tokens_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspSemanticTokensGuardTest = class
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
    procedure T1LspSemanticTokensGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.Classes,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_IDX = 'fixture indexed';
  ID_FULL = 'initialize advertises semanticTokensProvider.full = true';
  ID_LEG = 'legend.tokenTypes in the exact order';
  ID_MODS = 'legend.tokenModifiers = [declaration]';
  ID_ANS = 'the method is answered (not -32601)';
  ID_MULT = 'data is a multiple of 5 and non-empty';
  ID_DELTA = 'every delta is non-negative';
  ID_OVER = 'no two tokens overlap';
  ID_KW = 'keyword token at (0,0) len 4 (unit)';
  ID_COM = 'comment token on the comment line';
  ID_STR = 'string token of len 5 at the literal';
  ID_NUM = 'number token of len 2 at 42';
  ID_CLS = 'class token at TThing with the declaration bit';
  ID_MTH = 'method token at Thrice in the class declaration';
  ID_TWO = 'multi-line comment split per line (2 tokens, full line widths)';
  ID_S5 = 'S5: the declared name AFTER a multi-line comment continuation gets its declaration token (not the word in the comment)';
  ID_GONE = 'unknown file answers {data: []} (not an error)';
  ID_BIG1 = 'CONTROL: the 20k-line request returns tokens';
  ID_BIG2 = 'the 20k-line request finishes under 6000 ms';
  LEGEND = 'namespace,type,class,interface,enum,function,method,property,variable,parameter,keyword,comment,string,number,operator';
  T_KEYWORD = 10;
  T_COMMENT = 11;
  T_STRING = 12;
  T_NUMBER = 13;
  T_CLASS = 2;
  T_METHOD = 6;
  T_FUNCTION = 5;
  TOK_FIELDS = 5;
  BUDGET_MS = 6000;
  BIG_COUNT = 10000;
  ID_SEM = 11;
  ID_GONEREQ = 12;
  FIXTURE = '''
    unit uSem;
    // comment line
    interface

    type
      TThing = class
      public
        function Thrice(AValue: Integer): Integer;
      end;

    const
      CName = 'abc';

    implementation

    { two-line
      comment }
    { lead-in
      Gizmo was here } function Gizmo: Integer;
    begin
      Result:= 1;
    end;

    function TThing.Thrice(AValue: Integer): Integer;
    begin
      Result:= AValue * 3 + 42;
    end;

    end.
    ''';

type
  TTok = record
    Line, Col, Len, Typ, Mods: Integer;
  end;

/// <summary>Decodes LSP relative 5-tuples into absolute tokens; pDeltasOk reports a negative delta.</summary>
function Decode(pData: TJSONArray; out pDeltasOk: Boolean): TArray<TTok>;
begin
  Result:= nil;
  pDeltasOk:= True;
  var Ln: Integer:= 0;
  var Col: Integer:= 0;
  var I: Integer:= 0;
  while I + TOK_FIELDS - 1 < pData.Count do
  begin
    var Dl: Integer:= pData.Items[I].GetValue<Integer>;
    var Ds: Integer:= pData.Items[I + 1].GetValue<Integer>;
    if (Dl < 0) or (Ds < 0) then
      pDeltasOk:= False;
    if Dl > 0 then
    begin
      Inc(Ln, Dl);
      Col:= Ds;
    end
    else
      Inc(Col, Ds);
    var T: TTok;
    T.Line:= Ln;
    T.Col:= Col;
    T.Len:= pData.Items[I + 2].GetValue<Integer>;
    T.Typ:= pData.Items[I + 3].GetValue<Integer>;
    T.Mods:= pData.Items[I + 4].GetValue<Integer>;
    Result:= Result + [T];
    Inc(I, TOK_FIELDS);
  end;
end;

/// <summary>True when a token matches (pLen / pTyp / pDecl = -1 means "any").</summary>
function Has(const pToks: TArray<TTok>; pLine, pCol, pLen, pTyp: Integer; pDecl: Boolean): Boolean;  // dl:ok boolean-flag-parameter@c592 -- REVIEWED 2026-12-08 DTEST4F: test helper mirroring one runner function switch; splitting it would duplicate the session script
begin
  Result:= False;
  for var T: TTok in pToks do
    if (T.Line = pLine) and (T.Col = pCol) and ((pLen < 0) or (T.Len = pLen)) and ((pTyp < 0) or (T.Typ = pTyp)) and (not pDecl or ((T.Mods and 1) = 1)) then  // dl:ok boolean-expression-complexity@9bc1 -- REVIEWED 2026-12-08 DTEST4F: one transcribed token predicate of the runner
      Exit(True);
end;

/// <summary>First line index whose text matches the pattern (case-insensitive), -1 when none.</summary>
function LineOf(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TS2.Rx(pLines[I], pPattern) then
      Exit(I);
end;

procedure TDLT4fs4LspSemanticTokensGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4st');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uSem.pas', FIXTURE);
    var Fn: string:= Fx.P('src\uSem.pas');
    var Db: string:= Fx.P('sem.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add(ID_IDX, TFile.Exists(Db));
    var Lines: TArray<string>:= Fx.Text('src\uSem.pas').Replace(#13#10, #10).Split([#10]);
    var Uri: string:= TS4.Uri(Fn);
    var UriGone: string:= TS4.Uri(Fx.P('src\NoSuchUnit.pas'));
    var R: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db), [
      TT4fLspReq.Req('textDocument/semanticTokens/full', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}'),
      TT4fLspReq.Req('textDocument/semanticTokens/full', '{"textDocument":{"uri":' + TT4fRpc.JStr(UriGone) + '}}')], []);
    try
      var Init: TJSONValue:= R.ResultOf(1);
      var Prov: TJSONValue:= (if Init is TJSONObject then TJSONObject(Init).FindValue('capabilities.semanticTokensProvider') else nil);
      FRec.Add(ID_FULL, (Prov <> nil) and (Prov.FindValue('full') is TJSONTrue));
      var Types: string:= '';
      var Mods: string:= '';
      if Prov <> nil then
      begin
        for var V: TJSONValue in (Prov.FindValue('legend.tokenTypes') as TJSONArray) do
          Types:= Types + (if Types = '' then '' else ',') + V.Value;
        for var V: TJSONValue in (Prov.FindValue('legend.tokenModifiers') as TJSONArray) do
          Mods:= Mods + (if Mods = '' then '' else ',') + V.Value;
      end;
      FRec.Add(ID_LEG, Types = LEGEND, 'got=' + Types);
      FRec.Add(ID_MODS, Mods = 'declaration', 'got=' + Mods);
      var Res: TJSONValue:= R.ResultOf(ID_SEM);
      FRec.Add(ID_ANS, Res is TJSONObject);
      if Res is not TJSONObject then
        Exit;
      var Data: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('data', nil);
      FRec.Add(ID_MULT, (Data <> nil) and (Data.Count > 0) and (Data.Count mod TOK_FIELDS = 0), 'count=' + (if Data = nil then '0' else IntToStr(Data.Count)));
      var DeltasOk: Boolean;
      var Toks: TArray<TTok>:= (if Data = nil then nil else Decode(Data, DeltasOk));
      if Data = nil then
        DeltasOk:= True;
      FRec.Add(ID_DELTA, DeltasOk);
      var Overlap: Boolean:= False;
      for var I: Integer:= 1 to High(Toks) do
        if (Toks[I - 1].Line = Toks[I].Line) and (Toks[I].Col < Toks[I - 1].Col + Toks[I - 1].Len) then
          Overlap:= True;
      FRec.Add(ID_OVER, not Overlap);
      FRec.Add(ID_KW, Has(Toks, 0, 0, 4, T_KEYWORD, False));  // dl:ok magic-literal@8c3a -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var LCom: Integer:= LineOf(Lines, '^// comment line');
      FRec.Add(ID_COM, Has(Toks, LCom, 0, -1, T_COMMENT, False), 'line=' + IntToStr(LCom));
      var LStr: Integer:= LineOf(Lines, 'CName = ''abc''');
      FRec.Add(ID_STR, Has(Toks, LStr, Lines[LStr].IndexOf(''''), 5, T_STRING, False));  // dl:ok magic-literal@caf9 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var LNum: Integer:= LineOf(Lines, '\+ 42;');
      FRec.Add(ID_NUM, Has(Toks, LNum, Lines[LNum].IndexOf('42'), 2, T_NUMBER, False));
      var LCls: Integer:= LineOf(Lines, '^\s*TThing = class');
      FRec.Add(ID_CLS, Has(Toks, LCls, Lines[LCls].IndexOf('TThing'), 6, T_CLASS, True), 'line=' + IntToStr(LCls));  // dl:ok magic-literal@a9f4 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var LMth: Integer:= LineOf(Lines, '^\s*function Thrice');
      FRec.Add(ID_MTH, Has(Toks, LMth, Lines[LMth].IndexOf('Thrice'), 6, T_METHOD, True), 'line=' + IntToStr(LMth));  // dl:ok magic-literal@e0e6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var LTwo: Integer:= LineOf(Lines, '^\{ two-line');
      FRec.Add(ID_TWO, Has(Toks, LTwo, 0, Lines[LTwo].Length, T_COMMENT, False) and Has(Toks, LTwo + 1, 0, Lines[LTwo + 1].Length, T_COMMENT, False), 'line=' + IntToStr(LTwo));
      var LGiz: Integer:= LineOf(Lines, '^\s+Gizmo was here \} function Gizmo');
      var GizCol: Integer:= Lines[LGiz].IndexOf('Gizmo: Integer');
      FRec.Add(ID_S5, Has(Toks, LGiz, GizCol, 5, T_FUNCTION, True), 'line=' + IntToStr(LGiz) + ' col=' + IntToStr(GizCol));  // dl:ok magic-literal@f948 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var Gone: TJSONValue:= R.ResultOf(ID_GONEREQ);
      FRec.Add(ID_GONE, (R.ErrorOf(ID_GONEREQ) = nil) and (Gone is TJSONObject) and (TJSONObject(Gone).GetValue('data') is TJSONArray) and
        (TJSONObject(Gone).GetValue<TJSONArray>('data').Count = 0));
    finally
      R.Free;
    end;
    // TIMING BUDGET (B5 fix round 1, I1): a ~20k-line unit (one 10k-element const array and one 10k-statement block), indexed into its OWN db
    // (an unindexed file would time the ephemeral index instead of this handler), then ONE request timed as a whole lsp session
    var Sb: TStringBuilder:= TStringBuilder.Create;
    try
      Sb.Append('unit uBig;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  CBig: array[0..9999] of Integer = ('#13#10);
      for var I: Integer:= 0 to BIG_COUNT - 2 do
        Sb.Append('    ' + IntToStr(I) + ','#13#10);
      Sb.Append('    9999);'#13#10#13#10'procedure Big;'#13#10#13#10'implementation'#13#10#13#10'procedure Big;'#13#10'var'#13#10'  X: Integer;'#13#10'begin'#13#10'  X := 0;'#13#10);
      for var I: Integer:= 0 to BIG_COUNT - 1 do
        Sb.Append('  X := X + ' + IntToStr(I) + '; // step'#13#10);
      Sb.Append('end;'#13#10#13#10'end.'#13#10);
      Fx.Put('big\uBig.pas', Sb.ToString);
    finally
      Sb.Free;
    end;
    var BigDb: string:= Fx.P('big.sqlite');
    TS2.Index(Fx, Fx.P('big'), BigDb);
    var BigUri: string:= TS4.Uri(Fx.P('big\uBig.pas'));
    var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(ID_SEM, 'textDocument/semanticTokens/full', '{"textDocument":{"uri":' + TT4fRpc.JStr(BigUri) + '}}')) + TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}'));
    var B: TT4fRpcResult:= TS4.Lsp(Fx, ['--db', TT4fDb.Guard(BigDb)], Stdin);
    try
      var BigData: Integer:= 0;
      var BV: TJSONValue:= B.ResultOf(ID_SEM);
      if (BV is TJSONObject) and (TJSONObject(BV).GetValue('data') is TJSONArray) then
        BigData:= TJSONObject(BV).GetValue<TJSONArray>('data').Count;
      FRec.Add(ID_BIG1, BigData > 0, 'data=' + IntToStr(BigData));
      FRec.Add(ID_BIG2, B.Proc.ElapsedMs < BUDGET_MS, 'elapsed=' + IntToStr(B.Proc.ElapsedMs) + ' ms');
    finally
      B.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspSemanticTokensGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspSemanticTokensGuardTest.T1LspSemanticTokensGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspSemanticTokensGuardCheck', [ID_IDX, ID_FULL, ID_LEG, ID_MODS, ID_ANS, ID_MULT, ID_DELTA, ID_OVER, ID_KW, ID_COM, ID_STR, ID_NUM, ID_CLS,
    ID_MTH, ID_TWO, ID_S5, ID_GONE, ID_BIG1, ID_BIG2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspSemanticTokensGuardTest);

end.