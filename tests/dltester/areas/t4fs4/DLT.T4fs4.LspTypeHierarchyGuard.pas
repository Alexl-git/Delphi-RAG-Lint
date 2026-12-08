unit DLT.T4fs4.LspTypeHierarchyGuard;

/// <summary>Twin of run_lsp_type_hierarchy_guard.ps1 (lane 145 lsp): `textDocument/prepareTypeHierarchy`, `typeHierarchy/supertypes` and
/// `typeHierarchy/subtypes` on IShape; TBase(TInterfacedObject, IShape); TMid(TBase); TLeaf(TMid). initialize advertises typeHierarchyProvider;
/// prepare on TMid gives one item named TMid, on a routine name and on whitespace null; supertypes(TMid) = [TBase]; supertypes(TBase) = [IShape]
/// (TInterfacedObject is outside the index: left out, never guessed); subtypes(TBase) = [TMid] (direct only); subtypes(TLeaf) = []; a stale item
/// answers [] and not an error.</summary>
/// <remarks>11 tests, 1:1 with the runner's Check lines. Two scripted `lsp --db` sessions through TT4fRpc.LspSession; the second session echoes
/// the items the first returned. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_type_hierarchy_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspTypeHierarchyGuardTest = class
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
    procedure T1LspTypeHierarchyGuardCheck(const pId: string);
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
  ID_IDX = 'fixture indexed';
  ID_CAP = 'initialize advertises typeHierarchyProvider';
  ID_ANS = 'prepare answered (not -32601)';
  ID_P1 = 'prepare on TMid: one item named TMid';
  ID_P2 = 'prepare on a routine name -> null';
  ID_P3 = 'prepare on whitespace -> null';
  ID_S1 = 'supertypes(TMid) = [TBase]';
  ID_S2 = 'supertypes(TBase) = [IShape] (TInterfacedObject, outside the index, is left out)';
  ID_S3 = 'subtypes(TBase) = [TMid] (direct only, TLeaf is not a child)';
  ID_S4 = 'subtypes(TLeaf) = []';
  ID_S5 = 'a stale item answers [] not an error';
  FIXTURE = '''
    unit uTypes;

    interface

    uses
      System.Classes;

    type
      IShape = interface
        procedure Draw;
      end;

      TBase = class(TInterfacedObject, IShape)
      public
        procedure Draw;
      end;

      TMid = class(TBase)
      end;

      TLeaf = class(TMid)
      end;

    procedure Solo;

    implementation

    procedure TBase.Draw;
    begin
    end;

    procedure Solo;
    begin
    end;

    end.
    ''';

/// <summary>First line index at or after pFrom whose text matches pPattern; -1 when none.</summary>
function LineOf(const pLines: TArray<string>; const pPattern: string; pFrom: Integer = 0): Integer;
begin
  Result:= -1;
  for var I: Integer:= pFrom to High(pLines) do
    if TS2.Rx(pLines[I], pPattern) then
      Exit(I);
end;

/// <summary>The first item of a prepareTypeHierarchy reply (the runners' `@(result)[0]`); nil when none.</summary>
function FirstItem(pR: TT4fRpcResult; pId: Integer): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= pR.ResultOf(pId);
  if (V is TJSONArray) and (TJSONArray(V).Count > 0) then
    Result:= TJSONArray(V).Items[0] as TJSONObject
  else if V is TJSONObject then
    Result:= TJSONObject(V);
end;

/// <summary>The names of an array reply joined with ',' ('' for an empty array; '<null>' when the result is not an array).</summary>
function Names(pR: TT4fRpcResult; pId: Integer; out pCount: Integer): string;
begin
  Result:= '';
  pCount:= 0;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is not TJSONArray then
  begin
    pCount:= (if V = nil then 0 else 1);
    Exit('<null>');
  end;
  for var I: TJSONValue in TJSONArray(V) do
  begin
    Inc(pCount);
    Result:= Result + (if Result = '' then '' else ',') + I.GetValue<string>('name', '');
  end;
end;

procedure TDLT4fs4LspTypeHierarchyGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4th');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uTypes.pas', FIXTURE);
    var Fn: string:= Fx.P('src\uTypes.pas');
    var Db: string:= Fx.P('types.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add(ID_IDX, TFile.Exists(Db));
    var Lines: TArray<string>:= Fx.Text('src\uTypes.pas').Replace(#13#10, #10).Split([#10]);
    var Uri: string:= TS4.Uri(Fn);
    var LMid: Integer:= LineOf(Lines, '^  TMid = class');
    var LBase: Integer:= LineOf(Lines, '^  TBase = class');
    var LLeaf: Integer:= LineOf(Lines, '^  TLeaf = class');
    var LSolo: Integer:= LineOf(Lines, '^procedure Solo;$', LineOf(Lines, '^implementation') + 1);
    const MP = 'textDocument/prepareTypeHierarchy';
    var R1: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db), [
      TT4fLspReq.Req(MP, TT4fRpc.PosParams(Uri, LMid, 4)), TT4fLspReq.Req(MP, TT4fRpc.PosParams(Uri, LBase, 4)),  // dl:ok magic-literal@5dc6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TT4fLspReq.Req(MP, TT4fRpc.PosParams(Uri, LLeaf, 4)), TT4fLspReq.Req(MP, TT4fRpc.PosParams(Uri, LSolo, 10)),  // dl:ok magic-literal@edda -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TT4fLspReq.Req(MP, TT4fRpc.PosParams(Uri, 1, 0))], []);   // 11..15
    var IMid, IBase, ILeaf, IStale: string;
    try
      var Init: TJSONValue:= R1.ResultOf(1);
      FRec.Add(ID_CAP, (Init is TJSONObject) and (TJSONObject(Init).FindValue('capabilities.typeHierarchyProvider') is TJSONTrue));
      var Has11: Boolean:= R1.Response(11) <> nil;  // dl:ok magic-literal@4713 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_ANS, Has11 and (R1.ErrorOf(11) = nil));  // dl:ok magic-literal@8f21 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      if not Has11 then
        Exit;
      var N: Integer;
      var Nm: string:= Names(R1, 11, N);  // dl:ok magic-literal@9116 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_P1, (N = 1) and (Nm = 'TMid'), 'got=' + IntToStr(N) + '/' + Nm);
      FRec.Add(ID_P2, (R1.Response(14) <> nil) and R1.IsNullResult(14));  // dl:ok magic-literal@5564 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_P3, (R1.Response(15) <> nil) and R1.IsNullResult(15));  // dl:ok magic-literal@89b9 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var Mid: TJSONObject:= FirstItem(R1, 11);  // dl:ok magic-literal@8345 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      IMid:= Mid.ToJSON;
      IBase:= FirstItem(R1, 12).ToJSON;  // dl:ok magic-literal@0e82 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      ILeaf:= FirstItem(R1, 13).ToJSON;  // dl:ok magic-literal@3ae8 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      IStale:= '{"name":"TMid","kind":5,"uri":' + TT4fRpc.JStr(Uri) + ',"range":' + Mid.GetValue('range').ToJSON + ',"selectionRange":' + Mid.GetValue('selectionRange').ToJSON +
        ',"data":{"id":999999,"path":' + TT4fRpc.JStr(Fn) + '}}';
    finally
      R1.Free;
    end;
    var R2: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db), [
      TT4fLspReq.Req('typeHierarchy/supertypes', '{"item":' + IMid + '}'),     // 11
      TT4fLspReq.Req('typeHierarchy/supertypes', '{"item":' + IBase + '}'),    // 12
      TT4fLspReq.Req('typeHierarchy/subtypes', '{"item":' + IBase + '}'),      // 13
      TT4fLspReq.Req('typeHierarchy/subtypes', '{"item":' + ILeaf + '}'),      // 14
      TT4fLspReq.Req('typeHierarchy/supertypes', '{"item":' + IStale + '}')], []);   // 15
    try
      var N: Integer;
      var Nm: string:= Names(R2, 11, N);  // dl:ok magic-literal@8de3 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_S1, (N = 1) and (Nm = 'TBase'), 'got=' + Nm);
      Nm:= Names(R2, 12, N);  // dl:ok magic-literal@f85b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_S2, (N = 1) and (Nm = 'IShape'), 'got=' + Nm);
      Nm:= Names(R2, 13, N);  // dl:ok magic-literal@befc -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_S3, (N = 1) and (Nm = 'TMid'), 'got=' + Nm);
      Names(R2, 14, N);  // dl:ok magic-literal@4487 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_S4, (R2.Response(14) <> nil) and (N = 0));  // dl:ok magic-literal@c852 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Names(R2, 15, N);  // dl:ok magic-literal@31aa -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_S5, (R2.Response(15) <> nil) and (N = 0) and (R2.ErrorOf(15) = nil));  // dl:ok magic-literal@6824 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    finally
      R2.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspTypeHierarchyGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspTypeHierarchyGuardTest.T1LspTypeHierarchyGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspTypeHierarchyGuardCheck', [ID_IDX, ID_CAP, ID_ANS, ID_P1, ID_P2, ID_P3, ID_S1, ID_S2, ID_S3, ID_S4, ID_S5]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspTypeHierarchyGuardTest);

end.