unit DLT.T4fs5.V152FuscopeLspScope;

/// <summary>Twin of run_v152_FUSCOPE_lsp_scope.ps1 (1.52 lane FUSCOPE): the LSP honours the Find Usages scope -- textDocument/references defaults to scope symbol (the declaration the position is BOUND to), the client setting dragLint.usagesScope switches it to project, and draglint/usages takes "scope" + a position and answers like `usages --scope`.</summary>
/// <remarks>Same 4 checks as the runner (1:1), and L4 (2.7). Fixture: TAlpha.Run and TBeta.Run in one scratch .dpr project (DLT.T4fs5.Common ScopeFixture), A.Run called once, B.Run twice; one scripted LSP session on a scratch DB (stdin from a file, spawned private engine). The runner was listed realdb-blocked by a keyword match only. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FUSCOPE_lsp_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5V152FuscopeLspScopeTest = class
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
    procedure T1FuscopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs5.Common;

procedure TDLT4fs5V152FuscopeLspScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-fuscope');
  try
    var Db: string;
    var LineA: Integer;
    var UMain: string:= TT4s5.ScopeFixture(Fx, LineA, Db);
    var Pos: string:= TT4fRpc.PosParams(TT4fRpc.FileUri(UMain), LineA - 1, 4);
    var RefParams: string:= Pos.Substring(0, Pos.Length - 1) + ',"context":{"includeDeclaration":false}}';
    var R: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, Db, [
      TT4fLspReq.Req('textDocument/references', RefParams),
      TT4fLspReq.Req('draglint/usages', '{"name":"Run","file":' + TT4fRpc.JStr(UMain) + ',"line":' + IntToStr(LineA) + ',"col":5}'),
      TT4fLspReq.Req('draglint/usages', '{"name":"Run","scope":"project"}'),
      TT4fLspReq.Note('workspace/didChangeConfiguration', '{"settings":{"dragLint":{"usagesScope":"project"}}}'),
      TT4fLspReq.Req('textDocument/references', RefParams),
      TT4fLspReq.Note('workspace/didChangeConfiguration', '{"settings":{"dragLint":{"usagesGroup":"C:\\none\\Kept.groupproj"}}}'),
      TT4fLspReq.Req('draglint/usages', '{"name":"Run","scope":"group"}')], []);
    try
      var Want: string:= IntToStr(LineA) + ',' + IntToStr(LineA + 1) + ',' + IntToStr(LineA + 2);
      var L5: string:= TT4s5.UniqueJoin(TT4s5.RowLines(R, 14));
      var L2: string:= TT4s5.UniqueJoin(TT4s5.RowLines(R, 11));
      FRec.Add('P0 usagesScope=project: references = all three Run calls', L5 = Want, 'lines=' + L5 + ' want=' + Want);
      FRec.Add('L1 default (scope symbol): references at A.Run = the A.Run call only', L2 = IntToStr(LineA), 'lines=' + L2 + ' want=' + IntToStr(LineA));
      var U3: TJSONValue:= R.ResultOf(12);
      var Decl3: string:= '';
      for var D: TJSONValue in TT4s1.Arr(U3, 'declarations') do
        Decl3:= Decl3 + (if Decl3 = '' then '' else ',') + TT4s1.Str(D, 'qname');
      FRec.Add('L2 draglint/usages with a position: scope symbol, TAlpha.Run, 1 call',
        (U3 <> nil) and (TT4s1.Str(U3, 'scope') = 'symbol') and (Decl3 = 'uAlpha.TAlpha.Run') and (TT4s5.Cnt(U3, 'calls') = 1), 'result=' + (if U3 = nil then '<none>' else U3.ToString));
      var U6: TJSONValue:= R.ResultOf(15);
      var Text6: string:= if U6 = nil then '<none>' else U6.ToJSON;
      FRec.Add('L4 draglint/usages scope group without a group: the configured one', Text6.Contains('Kept.groupproj'), Text6);
      var U4: TJSONValue:= R.ResultOf(13);
      FRec.Add('L3 draglint/usages scope project: 2 declarations, 3 calls',
        (U4 <> nil) and (TT4s1.Str(U4, 'scope') = 'project') and (TT4s5.Cnt(U4, 'declarations') = 2) and (TT4s5.Cnt(U4, 'calls') = 3), 'result=' + (if U4 = nil then '<none>' else U4.ToString));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5V152FuscopeLspScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5V152FuscopeLspScopeTest.T1FuscopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FuscopeCheck', ['P0 usagesScope=project: references = all three Run calls', 'L1 default (scope symbol): references at A.Run = the A.Run call only',
    'L2 draglint/usages with a position: scope symbol, TAlpha.Run, 1 call', 'L3 draglint/usages scope project: 2 declarations, 3 calls',
    'L4 draglint/usages scope group without a group: the configured one']);
  TDUnitX.RegisterTestFixture(TDLT4fs5V152FuscopeLspScopeTest);

end.
