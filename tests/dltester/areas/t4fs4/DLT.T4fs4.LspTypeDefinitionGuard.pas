unit DLT.T4fs4.LspTypeDefinitionGuard;

/// <summary>Twin of run_lsp_type_definition_guard.ps1 (lane 145 lsp): `textDocument/typeDefinition`. initialize advertises
/// typeDefinitionProvider; on the field FFoo: TFoo, on the function Make: TFoo and on a use site of `Foo: TFoo` the answer is the `TFoo = class`
/// line (not the decoy TFoo2, not TBar); on `Obj: TBar` the TBar line (a different answer); on the type name TFoo its own declaration; honest
/// misses answer [] (never an error): an RTL type (Integer, not in the index), whitespace, a file the index does not hold.</summary>
/// <remarks>11 tests, 1:1 with the runner's Check lines. One scripted `lsp --db` session through TT4fRpc.LspSession (ids 11..18 / 2). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_type_definition_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspTypeDefinitionGuardTest = class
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
    procedure T1LspTypeDefinitionGuardCheck(const pId: string);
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
  ID_CAP = 'initialize advertises typeDefinitionProvider';
  ID_ANS = 'typeDefinition answered (not -32601)';
  ID_A = 'field FFoo: TFoo -> the TFoo class line';
  ID_B = 'function Make: TFoo -> the TFoo class line';
  ID_C = 'local Obj: TBar -> the TBar class line (differs from the TFoo answers)';
  ID_D = 'on the type name TFoo -> its own declaration';
  ID_E = 'local Foo: TFoo at a use site -> the TFoo class line';
  ID_F = 'Count: Integer (RTL type, not in the index) -> []';
  ID_G = 'whitespace -> []';
  ID_H = 'unindexed file -> []';
  FIXTURE = '''
    unit uTD;

    interface

    type
      TFoo = class
      public
        procedure Run;
      end;

      TFoo2 = class
      public
        procedure Other;
      end;

      TBar = class
      public
        FFoo: TFoo;
        Count: Integer;
        function Make: TFoo;
      end;

    procedure Demo;

    implementation

    procedure TFoo.Run;
    begin
    end;

    procedure TFoo2.Other;
    begin
    end;

    function TBar.Make: TFoo;
    begin
      Result:= FFoo;
    end;

    procedure Demo;
    var
      Obj: TBar;
      Foo: TFoo;
    begin
      Obj:= TBar.Create;
      Foo:= Obj.Make;
      Foo.Run;
      Obj.Count:= 1;
    end;

    end.
    ''';
  LOOSE = 'unit loose;'#10'interface'#10'procedure Z;'#10'implementation'#10'procedure Z;'#10'begin'#10'end;'#10'end.'#10;

/// <summary>First line index at or after pFrom whose text matches pPattern; -1 when none.</summary>
function LineOf(const pLines: TArray<string>; const pPattern: string; pFrom: Integer = 0): Integer;
begin
  Result:= -1;
  for var I: Integer:= pFrom to High(pLines) do
    if TS2.Rx(pLines[I], pPattern) then
      Exit(I);
end;

/// <summary>`@(result)` of the runners: the locations of a reply (an array's items, a single object as one, a null as one element).</summary>
function LocCount(pR: TT4fRpcResult; pId: Integer; out pLine: Integer): Integer;
begin
  Result:= 0;
  pLine:= -1;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is TJSONArray then
  begin
    Result:= TJSONArray(V).Count;
    if Result > 0 then
      pLine:= TJSONArray(V).Items[0].GetValue<Integer>('range.start.line', -1);
  end
  else if V is TJSONObject then
  begin
    Result:= 1;
    pLine:= TJSONObject(V).GetValue<Integer>('range.start.line', -1);
  end
  else if V <> nil then
    Result:= 1;
end;

procedure TDLT4fs4LspTypeDefinitionGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4td');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uTD.pas', FIXTURE);
    Fx.Put('loose.pas', LOOSE);
    var Db: string:= Fx.P('td.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add(ID_IDX, TFile.Exists(Db));
    var Lines: TArray<string>:= Fx.Text('src\uTD.pas').Replace(#13#10, #10).Split([#10]);
    var Uri: string:= TS4.Uri(Fx.P('src\uTD.pas'));
    var LooseUri: string:= TS4.Uri(Fx.P('loose.pas'));
    var LFooType: Integer:= LineOf(Lines, '^  TFoo = class');
    var LBarType: Integer:= LineOf(Lines, '^  TBar = class');
    var LField: Integer:= LineOf(Lines, '^    FFoo: TFoo;');
    var LMake: Integer:= LineOf(Lines, '^    function Make: TFoo;');
    var LCount: Integer:= LineOf(Lines, '^    Count: Integer;');
    var Demo: Integer:= LineOf(Lines, '^procedure Demo;$', LineOf(Lines, '^implementation') + 1);
    var LObjUse: Integer:= LineOf(Lines, '^  Foo:= Obj\.Make;', Demo);
    var LFooRun: Integer:= LineOf(Lines, '^  Foo\.Run;', Demo);
    const M = 'textDocument/typeDefinition';
    var R: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, TT4fDb.Guard(Db), [
      TT4fLspReq.Req(M, TT4fRpc.PosParams(Uri, LField, 6)),        // 11 FFoo  // dl:ok magic-literal@5a5f -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TT4fLspReq.Req(M, TT4fRpc.PosParams(Uri, LMake, 14)),        // 12 Make  // dl:ok magic-literal@f2b6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TT4fLspReq.Req(M, TT4fRpc.PosParams(Uri, LObjUse, 10)),      // 13 Obj in Foo:= Obj.Make  // dl:ok magic-literal@2a1b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TT4fLspReq.Req(M, TT4fRpc.PosParams(Uri, LFooType, 4)),      // 14 TFoo type name  // dl:ok magic-literal@b56b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TT4fLspReq.Req(M, TT4fRpc.PosParams(Uri, LCount, 6)),        // 15 Count: Integer  // dl:ok magic-literal@ef50 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TT4fLspReq.Req(M, TT4fRpc.PosParams(Uri, 1, 0)),             // 16 whitespace
      TT4fLspReq.Req(M, TT4fRpc.PosParams(LooseUri, 2, 5)),        // 17 unindexed file  // dl:ok magic-literal@fa1d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      TT4fLspReq.Req(M, TT4fRpc.PosParams(Uri, LFooRun, 3))], []); // 18 Foo in Foo.Run  // dl:ok magic-literal@60b7 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    try
      var Init: TJSONValue:= R.ResultOf(1);
      FRec.Add(ID_CAP, (Init is TJSONObject) and (TJSONObject(Init).FindValue('capabilities.typeDefinitionProvider') is TJSONTrue));
      var Errs: string:= '';
      for var Id: Integer:= 11 to 18 do  // dl:ok large-magic-number@b826, magic-literal@b826 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        if R.ErrorOf(Id) <> nil then
          Errs:= Errs + (if Errs = '' then '' else ',') + IntToStr(R.ErrorOf(Id).GetValue<Integer>('code', 0));
      var Has11: Boolean:= R.Response(11) <> nil;  // dl:ok magic-literal@d70d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_ANS, Has11 and (R.ErrorOf(11) = nil), (if Errs <> '' then 'error=' + Errs else ''));  // dl:ok magic-literal@600b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      if not Has11 then
        Exit;
      var N, Ln: Integer;
      N:= LocCount(R, 11, Ln);  // dl:ok magic-literal@f076 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_A, (N = 1) and (Ln = LFooType), Format('got=%d/%d want=%d', [N, Ln, LFooType]));
      N:= LocCount(R, 12, Ln);  // dl:ok magic-literal@07b5 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_B, (N = 1) and (Ln = LFooType), Format('got=%d/%d want=%d', [N, Ln, LFooType]));
      N:= LocCount(R, 13, Ln);  // dl:ok magic-literal@48ce -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_C, (N = 1) and (Ln = LBarType), Format('got=%d/%d want=%d', [N, Ln, LBarType]));
      N:= LocCount(R, 14, Ln);  // dl:ok magic-literal@dc3f -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_D, (N = 1) and (Ln = LFooType), Format('got=%d/%d want=%d', [N, Ln, LFooType]));
      N:= LocCount(R, 18, Ln);  // dl:ok large-magic-number@d920, magic-literal@d920 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_E, (N = 1) and (Ln = LFooType), Format('got=%d/%d want=%d', [N, Ln, LFooType]));
      FRec.Add(ID_F, (R.Response(15) <> nil) and (LocCount(R, 15, Ln) = 0) and (R.ErrorOf(15) = nil));  // dl:ok magic-literal@a871 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_G, (R.Response(16) <> nil) and (LocCount(R, 16, Ln) = 0) and (R.ErrorOf(16) = nil));  // dl:ok magic-literal@d659 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add(ID_H, (R.Response(17) <> nil) and (LocCount(R, 17, Ln) = 0) and (R.ErrorOf(17) = nil));  // dl:ok large-magic-number@e256, magic-literal@e256 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    finally
      R.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspTypeDefinitionGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspTypeDefinitionGuardTest.T1LspTypeDefinitionGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspTypeDefinitionGuardCheck', [ID_IDX, ID_CAP, ID_ANS, ID_A, ID_B, ID_C, ID_D, ID_E, ID_F, ID_G, ID_H]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspTypeDefinitionGuardTest);

end.