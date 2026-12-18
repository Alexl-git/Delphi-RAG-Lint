unit DLT.T170w.McpContextCap;

/// <summary>Twin of run_mcp_context_cap.ps1 (MCP-CTX-CAP, 1.42, owner ruling D9): the MCP tool get_context_bundle takes `max_body_tokens` (default 20000,
/// 0 = uncapped) and hands it to the bundler. M1: 350 engages the cap (body_cap 350 and omitted_bodies); C1: no argument is the default cap, which the
/// small type does not reach (no body_cap); C2: 0 is uncapped (no body_cap); M2: the tools/list schema advertises max_body_tokens.</summary>
/// <remarks>All 5 checks of the runner, one test case each (the ids are the runner's messages). A one-type scratch folder (TBig, 190 body lines) is
/// indexed into a scratch DB; each call is a spawned `serve` with one request on stdin. Category t170w.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_context_cap.ps1 twin.</summary>
  [TestFixture]
  [Category('t170w')]
  TDLT170wMcpContextCapTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1McpContextCapCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common;

const
  CHelperLines = 40;
  CAlphaBetaLines = 25;
  CBulkyLines = 100;
  CCap = 350;
  CExcerpt = 200;

/// <summary>A procedure body of pLines statements, with an optional first statement.</summary>
function Body(pLines: Integer; const pExtra: string): string;
begin
  Result:= 'begin'#13#10 + (if pExtra = '' then '' else '  ' + pExtra + #13#10) + DupeString('  FX := FX + 1;'#13#10, pLines) + 'end;'#13#10;
end;

/// <summary>The unit text of the runner's fixture (class TBig with four methods; the bodies are 40, 25, 25 and 100 lines).</summary>
function CapUnit: string;
begin
  Result:= 'unit uCap;'#13#10#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TBig = class'#13#10'  private'#13#10'    FX: Integer;'#13#10'  public'#13#10 +
    '    procedure Helper;'#13#10'    procedure Alpha;'#13#10'    procedure Beta;'#13#10'    procedure Bulky;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure TBig.Helper;'#13#10 + Body(CHelperLines, '') + #13#10 + 'procedure TBig.Alpha;'#13#10 + Body(CAlphaBetaLines, 'Helper;') + #13#10 + 'procedure TBig.Beta;'#13#10 +
    Body(CAlphaBetaLines, 'Helper;') + #13#10 + 'procedure TBig.Bulky;'#13#10 + Body(CBulkyLines, '') + #13#10#13#10'end.'#13#10;
end;

/// <summary>The get_context_bundle payload of uCap.TBig for the given extra arguments JSON ('' = none), parsed; the caller frees it.</summary>
function Bundle(const pDb, pWork, pExtra: string): TJSONObject;
begin
  var Args: string:= '{"qname":"uCap.TBig"' + (if pExtra = '' then '' else ',' + pExtra) + '}';
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, pWork, pDb, [TT4s7.CallLine(1, 'get_context_bundle', Args)], []);
  try
    var V: TJSONValue:= TJSONObject.ParseJSONValue(TT4s7.ToolText(R, 1));
    if V is TJSONObject then
      Exit(TJSONObject(V));
    V.Free;
    Result:= nil;
  finally
    R.Free;
  end;
end;

/// <summary>True when the bundle carries no body_cap member (absent or JSON null).</summary>
function NoBodyCap(pO: TJSONObject): Boolean;
begin
  Result:= (pO <> nil) and ((pO.GetValue('body_cap') = nil) or (pO.GetValue('body_cap') is TJSONNull));
end;

procedure TDLT170wMcpContextCapTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170w-ctxcap');
  try
    Fx.OutOnly:= True;
    Fx.Put('src\uCap.pas', CapUnit);
    var Db: string:= Fx.P('fx.sqlite');
    Fx.Run(['index', Fx.P('src'), '--db', Db]);
    FRec.Add('V the fixture index was built', TFile.Exists(Db), Db);
    var M: TJSONObject:= Bundle(Db, Fx.Work, '"max_body_tokens":' + IntToStr(CCap));
    var D: TJSONObject:= Bundle(Db, Fx.Work, '');
    var Z: TJSONObject:= Bundle(Db, Fx.Work, '"max_body_tokens":0');
    try
      var Om: TJSONArray:= nil;
      if M <> nil then
        Om:= M.GetValue('omitted_bodies') as TJSONArray;
      FRec.Add('M1 max_body_tokens=350 engages the cap (body_cap + omitted_bodies)', (M <> nil) and (M.GetValue<Integer>('body_cap', 0) = CCap) and
        (Om <> nil) and (Om.Count >= 1), 'bundle ' + (if M = nil then 'missing' else M.ToJSON));
      FRec.Add('C1 CONTROL no argument = the 20000 default, not reached by this type (no body_cap)', NoBodyCap(D));
      FRec.Add('C2 CONTROL max_body_tokens=0 is uncapped (no body_cap)', NoBodyCap(Z));
    finally
      M.Free;
      D.Free;
      Z.Free;
    end;
    var L: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Db, ['{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'], []);
    try
      FRec.Add('M2 the tool schema advertises max_body_tokens', L.Proc.StdOut.Contains('max_body_tokens'), Copy(L.Proc.StdOut, 1, CExcerpt));
    finally
      L.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170wMcpContextCapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170wMcpContextCapTest.T1McpContextCapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1McpContextCapCheck', ['V the fixture index was built',
    'M1 max_body_tokens=350 engages the cap (body_cap + omitted_bodies)',
    'C1 CONTROL no argument = the 20000 default, not reached by this type (no body_cap)',
    'C2 CONTROL max_body_tokens=0 is uncapped (no body_cap)',
    'M2 the tool schema advertises max_body_tokens']);
  TDUnitX.RegisterTestFixture(TDLT170wMcpContextCapTest);

end.
