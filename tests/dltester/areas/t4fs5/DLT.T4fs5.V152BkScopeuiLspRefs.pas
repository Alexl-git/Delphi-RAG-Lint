unit DLT.T4fs5.V152BkScopeuiLspRefs;

/// <summary>Twin of run_v152_BK-SCOPEUI_lsp_refs.ps1 (1.52 lane BK-SCOPEUI B47): textDocument/references on a member call lists each call ONCE (it used to list the call row and the member-access row), with usagesScope=project and with the default scope symbol.</summary>
/// <remarks>Same 4 checks as the runner (1:1). Fixture: TAlpha.Run called once, TBeta.Run twice as member calls (A.Run), indexed from a scratch .dpr into a scratch DB; one scripted LSP session (stdin from a file, spawned private engine). The runner was listed realdb-blocked by a keyword match only. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-SCOPEUI_lsp_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5V152BkScopeuiLspRefsTest = class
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
    procedure T1BkScopeuiCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs5.Common;

procedure TDLT4fs5V152BkScopeuiLspRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-scopeui');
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
      TT4fLspReq.Req('textDocument/references', RefParams)], []);
    try
      var Want: string:= IntToStr(LineA) + ',' + IntToStr(LineA + 1) + ',' + IntToStr(LineA + 2);
      var L5: TArray<Integer>:= TT4s5.RowLines(R, 14);
      var L2: TArray<Integer>:= TT4s5.RowLines(R, 11);
      FRec.Add('P0 usagesScope=project: still all three Run call lines (positive control)', TT4s5.UniqueJoin(L5) = Want, 'lines=' + TT4s5.Joined(L5) + ' want=' + Want);
      FRec.Add('R1 usagesScope=project: every call line is listed once', TT4s5.MaxPerLine(L5) = 1, 'rows per line max=' + IntToStr(TT4s5.MaxPerLine(L5)) + ' lines=' + TT4s5.Joined(L5));
      FRec.Add('R2 usagesScope=project: exactly 3 rows for 3 calls', Length(L5) = 3, 'rows=' + IntToStr(Length(L5)));
      FRec.Add('R3 default scope symbol: the A.Run call is listed once', TT4s5.Joined(L2) = IntToStr(LineA), 'lines=' + TT4s5.Joined(L2));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5V152BkScopeuiLspRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5V152BkScopeuiLspRefsTest.T1BkScopeuiCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkScopeuiCheck', ['P0 usagesScope=project: still all three Run call lines (positive control)', 'R1 usagesScope=project: every call line is listed once',
    'R2 usagesScope=project: exactly 3 rows for 3 calls', 'R3 default scope symbol: the A.Run call is listed once']);
  TDUnitX.RegisterTestFixture(TDLT4fs5V152BkScopeuiLspRefsTest);

end.
