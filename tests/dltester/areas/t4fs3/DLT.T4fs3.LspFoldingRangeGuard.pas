unit DLT.T4fs3.LspFoldingRangeGuard;

/// <summary>Twin of run_lsp_folding_range_guard.ps1: `textDocument/foldingRange` advertises its provider and folds the uses clause (kind imports), the class, the routine (leaving its final end; visible), the nested begin..end and a multi-line { } comment (kind comment), never a one-line comment, forward class or `begin end;`, every fold spans two lines inside the file, and an unreadable path answers [] (not an error).</summary>
/// <remarks>Same 13 checks as the runner (1:1). One scripted session (ids 11 / 12) against a spawned private engine; the fixture file is NOT indexed (a closed buffer is read from disk), an unrelated unit is. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_folding_range_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspFoldingRangeGuardTest = class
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
    procedure T1LspFoldingRangeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  Src =
    'unit uFold;'#10#10'interface'#10#10'uses'#10'  System.SysUtils,'#10'  System.Classes;'#10#10'{ a block comment'#10'  over two lines }'#10'// one line comment'#10#10 +
    'type'#10'  TFwd = class;'#10#10'  TThing = class'#10'  private'#10'    FValue: Integer;'#10'  public'#10'    procedure Run;'#10'  end;'#10#10'procedure Tiny;'#10#10 +
    'implementation'#10#10'procedure TThing.Run;'#10'begin'#10'  FValue:= 1;'#10'  if FValue > 0 then'#10'  begin'#10'    FValue:= 2;'#10'  end;'#10'end;'#10#10 +
    'procedure Tiny;'#10'begin end;'#10#10'end.'#10;
  IdFile = 11;
  IdGhost = 12;

/// <summary>The folds of the answer that start on pStart.</summary>
function FoldAt(pFolds: TJSONArray; pStart: Integer): TArray<TJSONValue>;
begin
  Result:= nil;
  for var V: TJSONValue in pFolds do
    if TT4s1.Str(V, 'startLine') = IntToStr(pStart) then
      Result:= Result + [V];
end;

procedure TDLT4fs3LspFoldingRangeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-fold');
  try
    Fx.Put('src\uOther.pas', 'unit uOther;'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('other\uFold.pas', Src);
    FRec.Add('unrelated unit indexed (the fixture itself is not)', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [
      TT4fLspReq.Req('textDocument/foldingRange', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Fx.P('other\uFold.pas'))) + '}}'),
      TT4fLspReq.Req('textDocument/foldingRange', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Fx.P('nothere.pas'))) + '}}')]);
    try
      FRec.Add('initialize advertises foldingRangeProvider', TT4s1.Str(R.ResultOf(1), 'capabilities.foldingRangeProvider') = 'true');
      FRec.Add('foldingRange answered (not -32601)', R.ResultOf(IdFile) <> nil, 'error=' + TT4s3.ErrText(R, IdFile));
      if R.ResultOf(IdFile) is not TJSONArray then
        Exit;
      var F: TJSONArray:= TJSONArray(R.ResultOf(IdFile));
      var LUses: Integer:= TT4s3.LineRx(Src, '^uses$');
      var LSemi: Integer:= TT4s3.LineRx(Src, '^  System\.Classes;');
      var LClass: Integer:= TT4s3.LineRx(Src, '^  TThing = class');
      var LClassEnd: Integer:= TT4s3.LineRx(Src, '^  end;$', LClass);
      var LRun: Integer:= TT4s3.LineRx(Src, '^procedure TThing\.Run;');
      var LRunEnd: Integer:= TT4s3.LineRx(Src, '^end;$', LRun);
      var LIfBegin: Integer:= TT4s3.LineRx(Src, '^  begin$', LRun);
      var LIfEnd: Integer:= TT4s3.LineRx(Src, '^  end;$', LIfBegin);
      var LCom: Integer:= TT4s3.LineRx(Src, '^\{ a block comment');
      var LOne: Integer:= TT4s3.LineRx(Src, '^// one line');
      var LFwd: Integer:= TT4s3.LineRx(Src, '^  TFwd = class;');
      var LTiny: Integer:= TT4s3.LineRx(Src, '^begin end;');
      var U: TArray<TJSONValue>:= FoldAt(F, LUses);
      FRec.Add('uses clause folds, kind imports, ending on its last line', (Length(U) = 1) and (TT4s1.Str(U[0], 'kind') = 'imports') and
        (TT4s1.Str(U[0], 'endLine') = IntToStr(LSemi)), 'n=' + IntToStr(Length(U)));
      var C: TArray<TJSONValue>:= FoldAt(F, LClass);
      FRec.Add('class folds from its header to the line before end;', (Length(C) = 1) and (TT4s1.Str(C[0], 'endLine') = IntToStr(LClassEnd - 1)),
        'n=' + IntToStr(Length(C)));
      var Ru: TArray<TJSONValue>:= FoldAt(F, LRun);
      FRec.Add('routine folds from its header, leaving the final end; visible', (Length(Ru) = 1) and (TT4s1.Str(Ru[0], 'endLine') = IntToStr(LRunEnd - 1)),  // dl:ok duplicate-code@a39e -- REVIEWED 2026-12-08 DTEST4F: each twin carries its runner's own frame / assertion sequence; a shared helper would hide the per-runner check order
        'n=' + IntToStr(Length(Ru)));
      var Ib: TArray<TJSONValue>:= FoldAt(F, LIfBegin);
      FRec.Add('the nested begin..end block folds from its begin', (Length(Ib) = 1) and (TT4s1.Str(Ib[0], 'endLine') = IntToStr(LIfEnd - 1)),
        'n=' + IntToStr(Length(Ib)));
      var Cm: TArray<TJSONValue>:= FoldAt(F, LCom);
      FRec.Add('multi-line { } comment folds, kind comment', (Length(Cm) = 1) and (TT4s1.Str(Cm[0], 'kind') = 'comment') and
        (TT4s1.Str(Cm[0], 'endLine') = IntToStr(LCom + 1)), 'n=' + IntToStr(Length(Cm)));
      FRec.Add('one-line comment does not fold', Length(FoldAt(F, LOne)) = 0);
      FRec.Add('one-line class forward does not fold', Length(FoldAt(F, LFwd)) = 0);
      FRec.Add('one-line begin end does not fold', Length(FoldAt(F, LTiny)) = 0);
      var Bad: Integer:= 0;
      for var V: TJSONValue in F do
        if (StrToIntDef(TT4s1.Str(V, 'endLine'), -1) <= StrToIntDef(TT4s1.Str(V, 'startLine'), 0)) or
          (StrToIntDef(TT4s1.Str(V, 'endLine'), -1) >= TT4s3.LineCount(Src)) then
          Inc(Bad);
      FRec.Add('every fold spans at least two lines and stays inside the file', Bad = 0);
      FRec.Add('an unreadable path answers [] (not an error)', (R.ResultOf(IdGhost) is TJSONArray) and (TJSONArray(R.ResultOf(IdGhost)).Count = 0) and
        (R.ErrorOf(IdGhost) = nil));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspFoldingRangeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspFoldingRangeGuardTest.T1LspFoldingRangeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspFoldingRangeCheck', ['unrelated unit indexed (the fixture itself is not)', 'initialize advertises foldingRangeProvider',
    'foldingRange answered (not -32601)', 'uses clause folds, kind imports, ending on its last line', 'class folds from its header to the line before end;',
    'routine folds from its header, leaving the final end; visible', 'the nested begin..end block folds from its begin', 'multi-line { } comment folds, kind comment',
    'one-line comment does not fold', 'one-line class forward does not fold', 'one-line begin end does not fold',
    'every fold spans at least two lines and stays inside the file', 'an unreadable path answers [] (not an error)']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspFoldingRangeGuardTest);

end.
