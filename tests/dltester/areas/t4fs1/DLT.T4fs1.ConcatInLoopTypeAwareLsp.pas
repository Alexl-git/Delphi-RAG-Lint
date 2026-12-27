unit DLT.T4fs1.ConcatInLoopTypeAwareLsp;

/// <summary>Twin of the `lsp --db` surface of run_concat_in_loop_type_aware.ps1 (the arm the t2c1 twin left out): with a STORE present the LSP publishDiagnostics of the open document report concat-in-loop only for string targets, unknown types and ambiguous names, never for Integer / Double / TArray / alias / inline-var / var-out-param / array-returning-function targets.</summary>
/// <remarks>The 20 per-surface checks of the runner for `lsp --db` (1:1; the located / indexed / no-store / parity checks stay in the t2c1 twin DLT.T2c1.ConcatInLoopTypeAware). The fixture is the t2c1 area's own tests\dltester\areas\t2c1\fixtures\ConcatTyped.pas.txt (read, never written). One scripted LSP session (TT4fRpc.LspSession on the project index of the scratch copy: initialize, initialized, didOpen, shutdown, stdin from a file, spawned engine); the lines are the `concat-in-loop` diagnostics of the textDocument/publishDiagnostics notifications, start line + 1, as the runner. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_concat_in_loop_type_aware.ps1 twin (lsp --db surface).</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1ConcatInLoopTypeAwareLspTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner's lsp surface.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConcatLspCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Surface = 'lsp --db';
  FndStatement = 'Fnd := Fnd + MakeRows(Count);';
  Names: array[0..18] of string = ('StringVar', 'IntegerVar', 'DoubleVar', 'ArrayVar', 'UnknownVar', 'IntResult', 'StrResult', 'Ambiguous', 'InlineDbl', 'InlineStr', 'ArrLiteral', 'AliasArr', 'FndString', 'InlArrLit', 'StrArrApp', 'StrArrCat', 'StrArrLocal', 'HunkApp', 'HunkCat');
  Needles: array[0..18] of string = ('S := S + Item;', 'Total := Total + Count;', 'Sum := Sum + D;', 'Arr := Arr + AOther;', 'M := M + Y;', 'Result := Result + N;', 'Result := Result + Piece;', 'Acc := Acc + W;', 'Inl := Inl + D;', 'InlS := InlS + Item;', 'Lit := Lit + [Count];', 'Al := Al + AOther;', 'Fnd := Fnd + Item;', 'InlA := InlA + [Count];', 'Result := Result + [Item];', 'Result := Result + AItems;', 'Rows := Rows + AItems;', 'Result := Result + [pBefore[VAt]];', 'Result := Result + VHunk.Lines;');

/// <summary>1-based number of the first line whose trimmed text equals pNeedle; -1 when none.</summary>
function LineTrim(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pNeedle then
      Exit(I + 1);
end;

procedure TDLT4fs1ConcatInLoopTypeAwareLspTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-cil');
  var Fired: TList<Integer>:= TList<Integer>.Create;
  try
    var Src: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t2c1\fixtures\ConcatTyped.pas.txt'), TEncoding.ASCII);
    Fx.Put('ConcatTyped.pas', Src);
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["concat-in-loop"] }');
    Fx.Put('App.dpr', 'program App;'#10#10'uses'#10'  ConcatTyped in ''ConcatTyped.pas'';'#10#10'begin'#10'end.'#10);
    var Db: string:= Fx.P('App.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', TT4fDb.Guard(Db)]);
    var Lines: TArray<string>:= Fx.Text('ConcatTyped.pas').Replace(#13#10, #10).Split([#10]);
    var Uri: string:= 'file:///' + Fx.P('ConcatTyped.pas').Replace('\', '/');
    var R: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, Db, [TT4fLspReq.Note('textDocument/didOpen',
      '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(Fx.Text('ConcatTyped.pas')) + '}}')], []);
    try
      for var N: TJSONObject in R.Notifications('textDocument/publishDiagnostics') do
      begin
        var P: TJSONValue:= N.GetValue('params');
        var D: TJSONValue:= (if P = nil then nil else P.FindValue('diagnostics'));
        if D is TJSONArray then
          for var X: TJSONValue in TJSONArray(D) do
            if TT4s1.Str(X, 'code') = 'concat-in-loop' then
              Fired.Add(StrToIntDef(TT4s1.Str(X.FindValue('range.start'), 'line'), -2) + 1);  // dl:ok magic-literal@28e1 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      end;
    finally
      R.Free;
    end;
    var Ln: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for var K: Integer:= 0 to High(Names) do
        Ln.Add(Names[K], LineTrim(Lines, Needles[K]));
      var Detail: string:= '';
      for var F: Integer in Fired do
        Detail:= Detail + (if Detail = '' then '' else ', ') + IntToStr(F);
      Detail:= 'fired=[' + Detail + ']';
      FRec.Add(Surface + ': string target S := S + Item MUST fire (positive control)', Fired.Contains(Ln['StringVar']), Detail);
      FRec.Add(Surface + ': string Result := Result + Piece MUST fire (positive control, Result path)', Fired.Contains(Ln['StrResult']));
      FRec.Add(Surface + ': UNKNOWN type M := M + Y MUST fire (recall kept)', Fired.Contains(Ln['UnknownVar']));
      FRec.Add(Surface + ': AMBIGUOUS name Acc (string here, Integer elsewhere) MUST fire', Fired.Contains(Ln['Ambiguous']));
      FRec.Add(Surface + ': Integer Total := Total + Count must NOT fire', not Fired.Contains(Ln['IntegerVar']));
      FRec.Add(Surface + ': Double Sum := Sum + D must NOT fire', not Fired.Contains(Ln['DoubleVar']));
      FRec.Add(Surface + ': TArray<Integer> Arr := Arr + AOther must NOT fire', not Fired.Contains(Ln['ArrayVar']));
      FRec.Add(Surface + ': Integer function Result := Result + N must NOT fire', not Fired.Contains(Ln['IntResult']));
      FRec.Add(Surface + ': INLINE string var InlS := InlS + Item MUST fire (positive control)', Fired.Contains(Ln['InlineStr']));
      FRec.Add(Surface + ': TArray literal append Lit := Lit + [Count] must NOT fire', not Fired.Contains(Ln['ArrLiteral']));
      FRec.Add(Surface + ': INLINE TArray InlA := InlA + [Count] must NOT fire', not Fired.Contains(Ln['InlArrLit']));
      FRec.Add(Surface + ': ALIAS-of-TArray Al := Al + AOther must NOT fire', not Fired.Contains(Ln['AliasArr']));
      var FndHits: Integer:= 0;
      for var I: Integer:= 0 to High(Lines) do
        if (Lines[I].Trim = FndStatement) and Fired.Contains(I + 1) then
          Inc(FndHits);
      FRec.Add(Surface + ': TArray local/var/out Fnd := Fnd + MakeRows(..) (name reused as string elsewhere) must NOT fire', FndHits = 0);
      FRec.Add(Surface + ': string Fnd := Fnd + Item in the OTHER routine MUST fire (positive control)', Fired.Contains(Ln['FndString']));
      FRec.Add(Surface + ': TArray<string> function Result := Result + [Item] must NOT fire', not Fired.Contains(Ln['StrArrApp']));
      FRec.Add(Surface + ': TArray<string> function Result := Result + AItems must NOT fire', not Fired.Contains(Ln['StrArrCat']));
      FRec.Add(Surface + ': TArray<string> local Rows := Rows + AItems must NOT fire', not Fired.Contains(Ln['StrArrLocal']));
      FRec.Add(Surface + ': TArray<string> function with a nested function: Result := Result + [pBefore[VAt]] must NOT fire', not Fired.Contains(Ln['HunkApp']));
      FRec.Add(Surface + ': TArray<string> function with a nested function: Result := Result + VHunk.Lines must NOT fire', not Fired.Contains(Ln['HunkCat']));
      FRec.Add(Surface + ': INLINE Double var Inl := Inl + D must NOT fire', not Fired.Contains(Ln['InlineDbl']));
    finally
      Ln.Free;
    end;
  finally
    Fired.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs1ConcatInLoopTypeAwareLspTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1ConcatInLoopTypeAwareLspTest.T1ConcatLspCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ConcatLspCheck', [Surface + ': string target S := S + Item MUST fire (positive control)',
    Surface + ': string Result := Result + Piece MUST fire (positive control, Result path)', Surface + ': UNKNOWN type M := M + Y MUST fire (recall kept)',
    Surface + ': AMBIGUOUS name Acc (string here, Integer elsewhere) MUST fire', Surface + ': Integer Total := Total + Count must NOT fire',
    Surface + ': Double Sum := Sum + D must NOT fire', Surface + ': TArray<Integer> Arr := Arr + AOther must NOT fire',
    Surface + ': Integer function Result := Result + N must NOT fire', Surface + ': INLINE string var InlS := InlS + Item MUST fire (positive control)',
    Surface + ': TArray literal append Lit := Lit + [Count] must NOT fire', Surface + ': INLINE TArray InlA := InlA + [Count] must NOT fire',
    Surface + ': ALIAS-of-TArray Al := Al + AOther must NOT fire',
    Surface + ': TArray local/var/out Fnd := Fnd + MakeRows(..) (name reused as string elsewhere) must NOT fire',
    Surface + ': string Fnd := Fnd + Item in the OTHER routine MUST fire (positive control)',
    Surface + ': TArray<string> function Result := Result + [Item] must NOT fire', Surface + ': TArray<string> function Result := Result + AItems must NOT fire',
    Surface + ': TArray<string> local Rows := Rows + AItems must NOT fire',
    Surface + ': TArray<string> function with a nested function: Result := Result + [pBefore[VAt]] must NOT fire',
    Surface + ': TArray<string> function with a nested function: Result := Result + VHunk.Lines must NOT fire',
    Surface + ': INLINE Double var Inl := Inl + D must NOT fire']);
  TDUnitX.RegisterTestFixture(TDLT4fs1ConcatInLoopTypeAwareLspTest);

end.
