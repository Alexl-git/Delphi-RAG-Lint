unit DLT.T4bs6.ExtParamchain;

/// <summary>Twin of run_v167_EXT_PARAMCHAIN.ps1 (DTEST4B slice 6, 1.68): a member chain rooted at a routine PARAMETER stores one data_flows 'ref' source row per member read (Params / Values at their member positions, each joined to a refs row with a member_accesses read), the param source itself is unchanged, field- and local-rooted chains are unchanged, and taint-html-output fires end to end on parameter-rooted sources.</summary>
/// <remarks>Same 16 checks as the runner, one test per Check line; the position numbers (line:col) of a ref row are part of the check detail, not of the test id. Fixture tests\autotest\fixtures\v167-PARAMCHAIN (stub WebBroker / Indy types, no library DB) is copied into the scratch folder and indexed with --library-db none; every engine call is a SPAWNED engine (DLT.T3s1.Common). Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_EXT_PARAMCHAIN.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6ExtParamchainTest = class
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
    procedure T1ExtParamchainCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

type
  TFlow = record
    DstLine: Integer;
    Kind: string;
    Index: Integer;
    Line: Integer;
    Col: Integer;
    Name: string;
    Via: Integer;
  end;

  TPcCtx = class
  public
    Src: TArray<string>;  // dl:ok public-field@f117 -- REVIEWED 2026-12-06 DTEST4B: fixture helper class of the twin: plain data holder read by the test body, a property adds nothing
    Flows: TArray<TFlow>;  // dl:ok public-field@b419 -- REVIEWED 2026-12-06 DTEST4B: fixture helper class of the twin: plain data holder read by the test body, a property adds nothing
    function LineOf(const pMarker: string): Integer;
    function ColOf(pLine: Integer; const pNeedle: string): Integer;
    function RefRows(pDstLine: Integer; const pName: string): TArray<TFlow>;
    function SrcSet(pDstLine: Integer): string;
  end;

function TPcCtx.LineOf(const pMarker: string): Integer;
begin
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains('{ ' + pMarker + ' }') then
      Exit(I + 1);
  raise EArgumentException.Create('marker ' + pMarker + ' not in the fixture');
end;

function TPcCtx.ColOf(pLine: Integer; const pNeedle: string): Integer;
begin
  Result:= Src[pLine - 1].IndexOf(pNeedle) + 1;
end;

function TPcCtx.RefRows(pDstLine: Integer; const pName: string): TArray<TFlow>;
begin
  Result:= nil;
  for var F: TFlow in Flows do
    if (F.DstLine = pDstLine) and (F.Kind = 'ref') and (F.Name = pName) then
      Result:= Result + [F];
end;

function TPcCtx.SrcSet(pDstLine: Integer): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: TFlow in Flows do
      if F.DstLine = pDstLine then
      begin
        var S: string:= F.Kind + ':' + F.Name + ':' + IntToStr(F.Via);
        if not L.Contains(S) then
          L.Add(S);
      end;
    L.Sort;
    Result:= '';
    for var S: string in L do
      Result:= Result + (if Result = '' then '' else ' ') + S;
  finally
    L.Free;
  end;
end;

function ParamChainRows(pRec: TC4Rec; pCtx: TPcCtx; const pMarker, pRoot, pTag: string): Integer;
begin
  Result:= pCtx.LineOf(pMarker);
  for var M: string in ['Params', 'Values'] do
  begin
    var R: TArray<TFlow>:= pCtx.RefRows(Result, M);
    var Want: Integer:= pCtx.ColOf(Result, pRoot + '.Params.Values');
    Want:= (if M = 'Params' then Want + Length(pRoot) + 1 else Want + Length(pRoot) + 8);  // dl:ok magic-literal@bc9c -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
    var Ok: Boolean:= (Length(R) = 1) and (R[0].Line = Result) and (R[0].Col = Want);
    pRec.Add(pTag + ' ' + pMarker + ': one ''ref ' + M + ''' row at the member position', Ok, 'wanted ' + IntToStr(Result) + ':' + IntToStr(Want) + ' got ' + IntToStr(Length(R)) + ' row(s)');
  end;
end;

procedure TDLT4bs6ExtParamchainTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6pc');
  var Ctx: TPcCtx:= TPcCtx.Create;
  try
    TT4s.CopyTop(Fx, 'tests\autotest\fixtures\v167-PARAMCHAIN', '.');
    var Db: string:= Fx.P('pc.sqlite');
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db, '--library-db', 'none', '--quiet']);
    Ctx.Src:= TFile.ReadAllLines(Fx.P('uParamChain.pas'));
    var Fr: TTwinRows:= TT3.Sql(Fx, Db, 'select d.dst_line, d.src_kind, d.src_index, d.src_line, d.src_col, d.src_name, d.via_local from data_flows d where d.val_class = ''''');
    for var R: Integer:= 0 to Fr.Count - 1 do
    begin
      var F: TFlow;
      F.DstLine:= StrToIntDef(Fr.Cell(R, 'dst_line'), 0);
      F.Kind:= Fr.Cell(R, 'src_kind');
      F.Index:= StrToIntDef(Fr.Cell(R, 'src_index'), 0);
      F.Line:= StrToIntDef(Fr.Cell(R, 'src_line'), 0);
      F.Col:= StrToIntDef(Fr.Cell(R, 'src_col'), 0);
      F.Name:= Fr.Cell(R, 'src_name');
      F.Via:= StrToIntDef(Fr.Cell(R, 'via_local'), 0);
      Ctx.Flows:= Ctx.Flows + [F];
    end;
    // c1 / c3-c5 -- the parameter-rooted chains
    var L1: Integer:= ParamChainRows(FRec, Ctx, 'pc-param-arg', 'ARequestInfo', 'c1');
    ParamChainRows(FRec, Ctx, 'pc-param-write', 'ARequestInfo', 'c3');
    ParamChainRows(FRec, Ctx, 'pc-constparam-arg', 'ARequestInfo', 'c4');
    ParamChainRows(FRec, Ctx, 'pc-varparam-arg', 'ARequestInfo', 'c5');
    // c2 -- every 'ref' row of the four param chains joins refs + member_accesses (mode read)
    var Lines: string:= Format('%d,%d,%d,%d', [Ctx.LineOf('pc-param-arg'), Ctx.LineOf('pc-param-write'), Ctx.LineOf('pc-constparam-arg'), Ctx.LineOf('pc-varparam-arg')]);
    var J: TTwinRows:= TT3.Sql(Fx, Db, 'select d.src_line, d.src_col, d.src_name, (select count(*) from refs r join member_accesses ma on ma.ref_id = r.id '
      + 'where r.file_id = d.file_id and r.start_line = d.src_line and r.start_col = d.src_col and ma.mode = ''read'') AS joined '
      + 'from data_flows d where d.src_kind = ''ref'' and d.val_class = '''' and d.dst_line in (' + Lines + ')');
    var Unjoined: Integer:= 0;
    for var R: Integer:= 0 to J.Count - 1 do
      if StrToIntDef(J.Cell(R, 'joined'), 0) < 1 then
        Inc(Unjoined);
    FRec.Add('c2 the 8 param-chain ref rows each land on a refs row with a member_accesses read', (J.Count = 8) and (Unjoined = 0), Format('rows %d, unjoined %d', [J.Count, Unjoined]));  // dl:ok magic-literal@61fd -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
    // c6 -- the param source is still there, unchanged
    var Pn: Integer:= 0;
    var P0: TFlow:= Default(TFlow);
    for var F: TFlow in Ctx.Flows do
      if (F.DstLine = L1) and (F.Kind = 'param') then
      begin
        Inc(Pn);
        P0:= F;
      end;
    FRec.Add('c6 pc-param-arg keeps its param source (index 0, ARequestInfo)', (Pn = 1) and (P0.Index = 0) and (P0.Name = 'ARequestInfo'));
    // c7 / c8 -- positive controls: field- and local-rooted chains unchanged
    var Fs: string:= Ctx.SrcSet(Ctx.LineOf('pc-field-arg'));
    FRec.Add('c7 control pc-field-arg rows unchanged', Fs = 'dsfield:next:0 field:FReq:0 ref:Params:0 ref:Values:0', 'got ''' + Fs + '''');
    var Ls: string:= Ctx.SrcSet(Ctx.LineOf('pc-local-arg'));
    FRec.Add('c8 control pc-local-arg rows unchanged, no ref row', Ls = 'dsfield:next:0 field:FReq:1', 'got ''' + Ls + '''');
    // c9-c12 -- end to end: the existing taint-html-output rule over the stored rows
    var Hits: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--enable', 'taint-html-output', '--rule', 'taint-html-output', '--quiet']);
    var HitsAt: TFunc<string, TArray<TTwinFind>>:=
      function(pMarker: string): TArray<TTwinFind>
      begin
        Result:= nil;
        var Ln: Integer:= Ctx.LineOf(pMarker);
        for var H: TTwinFind in Hits do
          if (H.Rule = 'taint-html-output') and (H.Line = Ln) then
            Result:= Result + [H];
      end;
    var H1: TArray<TTwinFind>:= HitsAt('pc-web-param-html');
    FRec.Add('c9 taint-html-output fires on pc-web-param-html from TWebRequest.QueryFields', (Length(H1) = 1) and H1[0].Msg.Contains('TWebRequest.QueryFields'), IntToStr(Length(H1)));
    H1:= HitsAt('pc-indy-param-html');
    FRec.Add('c10 taint-html-output fires on pc-indy-param-html from TIdHTTPRequestInfo.Params', (Length(H1) = 1) and H1[0].Msg.Contains('TIdHTTPRequestInfo.Params'), IntToStr(Length(H1)));
    H1:= HitsAt('pc-web-field-html');
    FRec.Add('c11 instrument: taint-html-output fires on the field-rooted pc-web-field-html', Length(H1) = 1, IntToStr(Length(H1)));
    H1:= HitsAt('pc-param-nonsource-html');
    FRec.Add('c12 negative: pc-param-nonsource-html is silent', Length(H1) = 0, IntToStr(Length(H1)));
  finally
    Ctx.Free;
    Fx.Free;
  end;
end;

procedure TDLT4bs6ExtParamchainTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6ExtParamchainTest.T1ExtParamchainCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExtParamchainCheck', [
    'c1 pc-param-arg: one ''ref Params'' row at the member position',
    'c1 pc-param-arg: one ''ref Values'' row at the member position',
    'c3 pc-param-write: one ''ref Params'' row at the member position',
    'c3 pc-param-write: one ''ref Values'' row at the member position',
    'c4 pc-constparam-arg: one ''ref Params'' row at the member position',
    'c4 pc-constparam-arg: one ''ref Values'' row at the member position',
    'c5 pc-varparam-arg: one ''ref Params'' row at the member position',
    'c5 pc-varparam-arg: one ''ref Values'' row at the member position',
    'c2 the 8 param-chain ref rows each land on a refs row with a member_accesses read',
    'c6 pc-param-arg keeps its param source (index 0, ARequestInfo)',
    'c7 control pc-field-arg rows unchanged',
    'c8 control pc-local-arg rows unchanged, no ref row',
    'c9 taint-html-output fires on pc-web-param-html from TWebRequest.QueryFields',
    'c10 taint-html-output fires on pc-indy-param-html from TIdHTTPRequestInfo.Params',
    'c11 instrument: taint-html-output fires on the field-rooted pc-web-field-html',
    'c12 negative: pc-param-nonsource-html is silent']);
  TDUnitX.RegisterTestFixture(TDLT4bs6ExtParamchainTest);

end.
