unit DLT.V170hoverdoc.ModelDoc;

/// <summary>Lane HOVERDOC (1.70, row f): the IDE hover card is drawn from the STRUCTURED model of
/// `draglint/hoverBundle` (the plugin's RenderModel), never from its markdown, and that model carried only the
/// doc summary -- so the card showed no doc comment while CLI `hover` printed the whole of it. The model now carries
/// `doc_lines`: the doc section exactly as CLI `hover` (plain) prints it, built by one helper (HoverDocLines).</summary>
/// <remarks>Fixture written to a scratch folder and indexed into a scratch DB; one scripted `lsp` session (didOpen with
/// the disk text, as the plugin syncs its buffer, then hoverBundle at the call, at the declaration and on an
/// undocumented routine, and textDocument/hover at the call). Every engine call is a spawned engine. Controls: CLI
/// plain prints the doc (positive), the undocumented routine gets no doc lines (no invented doc), the markdown keeps
/// carrying the doc. Category v170hoverdoc.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>hoverBundle model carries the doc comment CLI hover prints.</summary>
  [TestFixture]
  [Category('v170hoverdoc')]
  TDLTV170HoverdocModelDocTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V170HoverdocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  CUnit = 'hovdoc.pas';
  CQName = 'hovdoc.TWorker.ApplyDelta';
  CSummary = 'Applies the delta and reports how many rows moved.';
  CParam = 'Rows to apply; must not be nil.';
  CReturns = 'Number of rows applied.';
  CRaises = 'Raised if the pipe closes mid-write.';
  CRemarks = 'Not thread-safe; call from the owning thread only.';
  CSrc = 'unit hovdoc;'#10'interface'#10'type'#10'  TWorker = class'#10'  public'#10 +
    '    /// <summary>' + CSummary + '</summary>'#10 +
    '    /// <param name="ADelta">' + CParam + '</param>'#10 +
    '    /// <returns>' + CReturns + '</returns>'#10 +
    '    /// <exception cref="EPipeError">' + CRaises + '</exception>'#10 +
    '    /// <remarks>' + CRemarks + '</remarks>'#10 +
    '    function ApplyDelta(const ADelta: string; ACount: Integer): Integer;'#10'  end;'#10 +
    'procedure Driver;'#10'procedure Bare;'#10'implementation'#10 +
    'function TWorker.ApplyDelta(const ADelta: string; ACount: Integer): Integer;'#10'begin'#10'  Result := ACount;'#10'end;'#10 +
    'procedure Bare;'#10'begin'#10'  Writeln(''bare'');'#10'end;'#10 +
    'procedure Driver;'#10'var'#10'  W: TWorker;'#10'begin'#10'  W := TWorker.Create;'#10'  W.ApplyDelta(''x'', 1);'#10'  Bare;'#10'end;'#10 +
    'end.'#10;

/// <summary>The model's doc_lines of a hoverBundle answer, joined with LF; '&lt;none&gt;' when the key is absent.</summary>
/// <param name="pBundle">The bundle result object (nil allowed).</param>
/// <returns>The joined lines.</returns>
function DocLinesOf(pBundle: TJSONValue): string;
begin
  Result:= '<none>';
  if pBundle is not TJSONObject then Exit;
  var M: TJSONValue:= TJSONObject(pBundle).GetValue('model');
  if (M is not TJSONObject) or (TJSONObject(M).GetValue('doc_lines') = nil) then Exit;
  Result:= '';
  for var L: TJSONValue in TT4s1.Arr(M, 'doc_lines') do
    Result:= Result + L.Value + #10;
end;

/// <summary>Whether every LF-separated line of pLines occurs in pText (CRLF-insensitive).</summary>
/// <param name="pLines">The lines.</param>
/// <param name="pText">The text searched.</param>
/// <returns>True when each non-empty line is found.</returns>
function AllLinesIn(const pLines, pText: string): Boolean;
begin
  Result:= True;
  var T: string:= pText.Replace(#13, '');
  for var L: string in pLines.Split([#10]) do
    if (L <> '') and not T.Contains(L) then Exit(False);
end;

procedure TDLTV170HoverdocModelDocTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170hoverdoc');
  try
    Fx.Put(CUnit, CSrc);
    var Ix: TC4Res:= Fx.Index;
    FRec.Add('built the fixture index', Ix.Code = 0, Ix.Out);
    var Src: string:= Fx.Text(CUnit);
    var Plain: TC4Res:= Fx.Run(['hover', '--qname', CQName, '--db', Fx.Db]);
    FRec.Add('p1 positive control: CLI hover prints the remarks', Plain.Out.Contains(CRemarks), Plain.Out);
    var Uri: string:= 'file:///' + Fx.P(CUnit).Replace('\', '/');
    var CallLn: Integer:= TT4s1.Line0(Src, 'W.ApplyDelta(');
    var DeclLn: Integer:= TT4s1.Line0(Src, '    function ApplyDelta(');
    var BareLn: Integer:= TT4s1.Line0(Src, '  Bare;');
    var LR: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, Fx.Db, [TT4fLspReq.Note('textDocument/didOpen',
      '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(Src) + '}}'),
      TT4fLspReq.Req('draglint/hoverBundle', TT4fRpc.PosParams(Uri, CallLn, Length('  W.Apply'))),
      TT4fLspReq.Req('draglint/hoverBundle', TT4fRpc.PosParams(Uri, DeclLn, Length('    function Apply'))),
      TT4fLspReq.Req('draglint/hoverBundle', TT4fRpc.PosParams(Uri, BareLn, Length('  Ba'))),
      TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(Uri, CallLn, Length('  W.Apply')))], []);
    try
      var AtCall: string:= DocLinesOf(LR.ResultOf(T4F_LSP_ID_FIRST));
      FRec.Add('b1 hoverBundle model at the call carries doc_lines', (AtCall <> '<none>') and (AtCall <> ''), AtCall);
      FRec.Add('b2 doc_lines hold summary, param, returns, raises and remarks',
        AtCall.Contains(CSummary) and AtCall.Contains(CParam) and AtCall.Contains(CReturns) and AtCall.Contains(CRaises)
        and AtCall.Contains(CRemarks), AtCall);
      FRec.Add('b3 every doc line is a line CLI hover prints', (AtCall <> '<none>') and (AtCall <> '') and AllLinesIn(AtCall, Plain.Out),
        'model=' + AtCall + ' | cli=' + Plain.Out);
      var AtDecl: string:= DocLinesOf(LR.ResultOf(T4F_LSP_ID_FIRST + 1));
      FRec.Add('b4 the declaration answers the same doc_lines as the call', (AtDecl = AtCall) and (AtCall <> '') and (AtCall <> '<none>'), AtDecl);
      var AtBare: string:= DocLinesOf(LR.ResultOf(T4F_LSP_ID_FIRST + 2));
      FRec.Add('c1 control: an undocumented routine has empty doc_lines', AtBare = '', AtBare);
      var Md: string:= '';
      var HV: TJSONValue:= LR.ResultOf(T4F_LSP_ID_FIRST + 3);
      if HV is TJSONObject then
        Md:= TT4s1.Str(TJSONObject(HV).GetValue('contents'), 'value');
      FRec.Add('c2 textDocument/hover markdown still carries the remarks', Md.Contains(CRemarks), Md);
    finally
      LR.Free;
    end;
    var Js: TC4Res:= Fx.Run(['hover', '--qname', CQName, '--db', Fx.Db, '--format', 'json']);
    FRec.Add('j1 CLI hover --format json carries the same doc_lines', Js.Out.Contains('"doc_lines":[') and Js.Out.Contains(CRemarks), Js.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV170HoverdocModelDocTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV170HoverdocModelDocTest.V170HoverdocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V170HoverdocCheck', ['built the fixture index',
    'p1 positive control: CLI hover prints the remarks',
    'b1 hoverBundle model at the call carries doc_lines',
    'b2 doc_lines hold summary, param, returns, raises and remarks',
    'b3 every doc line is a line CLI hover prints',
    'b4 the declaration answers the same doc_lines as the call',
    'c1 control: an undocumented routine has empty doc_lines',
    'c2 textDocument/hover markdown still carries the remarks',
    'j1 CLI hover --format json carries the same doc_lines']);
  TDUnitX.RegisterTestFixture(TDLTV170HoverdocModelDocTest);

end.
