unit DLT.T4fs3.LspCodeLensGuard;

/// <summary>Twin of run_lsp_code_lens_guard.ps1: `textDocument/codeLens` answers, advertises codeLensProvider {resolveProvider:false}, titles the callers count (3 callers / 1 caller / 0 callers), keeps range zero-width at character 0 on the declaration line, carries the draglint.showCallers [uri, line] command, lenses routines only and answers [] for an unknown file.</summary>
/// <remarks>Same 20 checks as the runner (1:1; the runner's per-routine loop is unrolled). Two scripted sessions against a spawned private engine on a scratch fixture DB (stdin from a file); lines are computed from the fixture text. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_code_lens_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspCodeLensGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspCodeLensCheck(const pId: string);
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
  Keys: array[0..2] of string = ('procedure Thrice;', 'procedure Once;', 'procedure Never;');
  Wants: array[0..2] of string = ('3 callers', '1 caller', '0 callers');
  LensId = 11;

/// <summary>The lens object of pLens whose range starts on pLine, nil when none.</summary>
function LensAt(pLens: TJSONArray; pLine: Integer): TJSONObject;
begin
  Result:= nil;
  for var V: TJSONValue in pLens do
    if TT4s1.Str(V, 'range.start.line') = IntToStr(pLine) then
      Exit(V as TJSONObject);
end;

procedure TDLT4fs3LspCodeLensGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-lens');
  try
    Fx.Put('src\uLens.pas', LensSrc);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uLens.pas'));
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [TT4fLspReq.Req('textDocument/codeLens', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')]);
    try
      var Init: TJSONValue:= R.ResultOf(1);
      var Cap: TJSONValue:= nil;
      if Init is TJSONObject then
        Cap:= TJSONObject(Init).GetValue<TJSONObject>('capabilities').GetValue('codeLensProvider');
      FRec.Add('initialize advertises codeLensProvider {resolveProvider:false}',
        (Cap is TJSONObject) and (TJSONObject(Cap).GetValue('resolveProvider') is TJSONFalse), 'caps=' + (if Init <> nil then Init.ToString else ''));
      var Lens: TJSONArray:= nil;
      if R.ResultOf(LensId) is TJSONArray then
        Lens:= R.ResultOf(LensId) as TJSONArray;
      FRec.Add('the method answered (not -32601)', Lens <> nil, 'error=' + (if R.ErrorOf(LensId) <> nil then R.ErrorOf(LensId).ToString else ''));
      if Lens = nil then
        Exit;
      FRec.Add('exactly four lenses: the three methods plus Driver (routines only)', Lens.Count = 4, 'got=' + IntToStr(Lens.Count));  // dl:ok magic-literal@3142 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      for var I: Integer:= 0 to High(Keys) do
      begin
        var Ln: Integer:= TT4s1.Line0(LensSrc, Keys[I]);
        var L: TJSONObject:= LensAt(Lens, Ln);
        FRec.Add('lens on the ''' + Keys[I] + ''' declaration line', L <> nil);
        var Cmd: TJSONObject:= nil;
        var Rg: TJSONObject:= nil;
        if L <> nil then
        begin
          Cmd:= L.GetValue('command') as TJSONObject;
          Rg:= L.GetValue('range') as TJSONObject;
        end;
        FRec.Add('title of ''' + Keys[I] + ''' is ''' + Wants[I] + '''', (Cmd <> nil) and (TT4s1.Str(Cmd, 'title') = Wants[I]),
          'got=' + TT4s1.Str(Cmd, 'title'));
        FRec.Add('range of ''' + Keys[I] + ''' is zero-width at character 0',
          (Rg <> nil) and (TT4s1.Str(Rg.GetValue('start'), 'character') = '0') and (TT4s1.Str(Rg.GetValue('end'), 'character') = '0') and
          (TT4s1.Str(Rg.GetValue('end'), 'line') = IntToStr(Ln)));
        FRec.Add('command of ''' + Keys[I] + ''' is draglint.showCallers', (Cmd <> nil) and (TT4s1.Str(Cmd, 'command') = 'draglint.showCallers'));
        var Args: TArray<TJSONValue>:= TT4s1.Arr(Cmd, 'arguments');
        FRec.Add('arguments of ''' + Keys[I] + ''' = [uri, line]', (Length(Args) = 2) and (Args[1].Value = IntToStr(Ln)) and
          Args[0].Value.StartsWith('file:') and Args[0].Value.EndsWith('uLens.pas'), 'got=' + (if Cmd <> nil then Cmd.ToString else ''));
      end;
      var FieldLn: Integer:= TT4s1.Line0(LensSrc, 'FCount: Integer;');
      var PropLn: Integer:= TT4s1.Line0(LensSrc, 'property Count');
      FRec.Add('no lens on the field or property line', (LensAt(Lens, FieldLn) = nil) and (LensAt(Lens, PropLn) = nil));
    finally
      R.Free;
    end;
    var R2: TT4fRpcResult:= TT4s1.Lsp(Fx, [TT4fLspReq.Req('textDocument/codeLens', '{"textDocument":{"uri":"file:///c%3A/no/such/dir/Nope.pas"}}')]);
    try
      FRec.Add('unknown URI answers [] (not an error)', (R2.ResultOf(LensId) is TJSONArray) and (TJSONArray(R2.ResultOf(LensId)).Count = 0) and
        (R2.ErrorOf(LensId) = nil));
    finally
      R2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspCodeLensGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspCodeLensGuardTest.T1LspCodeLensCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspCodeLensCheck', ['fixture indexed', 'initialize advertises codeLensProvider {resolveProvider:false}', 'the method answered (not -32601)',
    'exactly four lenses: the three methods plus Driver (routines only)',
    'lens on the ''procedure Thrice;'' declaration line', 'title of ''procedure Thrice;'' is ''3 callers''', 'range of ''procedure Thrice;'' is zero-width at character 0',
    'command of ''procedure Thrice;'' is draglint.showCallers', 'arguments of ''procedure Thrice;'' = [uri, line]',
    'lens on the ''procedure Once;'' declaration line', 'title of ''procedure Once;'' is ''1 caller''', 'range of ''procedure Once;'' is zero-width at character 0',
    'command of ''procedure Once;'' is draglint.showCallers', 'arguments of ''procedure Once;'' = [uri, line]',
    'lens on the ''procedure Never;'' declaration line', 'title of ''procedure Never;'' is ''0 callers''', 'range of ''procedure Never;'' is zero-width at character 0',
    'command of ''procedure Never;'' is draglint.showCallers', 'arguments of ''procedure Never;'' = [uri, line]',
    'no lens on the field or property line', 'unknown URI answers [] (not an error)']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspCodeLensGuardTest);

end.
