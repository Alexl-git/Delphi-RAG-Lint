unit DLT.T4fs2.LspC9PreprocessGuard;

/// <summary>Twin of run_lsp_c9_preprocess_guard.ps1 (LSP backlog C9): the LSP's own tree-sitter parse (semantic tokens, inlay hints) parses the
/// PREPROCESSED text. On fixture uPpC9 with alternative {$IFDEF MSWINDOWS} / {$IFDEF POSIX} bodies: `lsp --no-preprocess` DOES emit a token on
/// the inactive body (lines 23-25) and a hint on the inactive call (24) -- proving the fixture needs the preprocessor; the default lsp emits no
/// token there, keeps the active `begin` (18) and the `begin` after the block (29), gives inlay hints on exactly lines 19 and 31, lists CurDir
/// once (documentSymbol, line 5 columns 0-24), a re-casing rename (TWICE) edits 7, 11, 19, 31 and never 24, and a rename Twice -> Double is
/// refused ([no-ref-occurrence] at line 24).</summary>
/// <remarks>One test per Check line of the runner (10). Every engine call is a spawned scripted lsp session (stdin from a file) on a scratch DB
/// in a TC4Fx folder; DRAGLINT_RENAME_TEST_UNGATED=1 is set during the sessions (the rename proof's own test seam), restored afterwards.
/// Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_c9_preprocess_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2LspC9PreprocessGuardTest = class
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
    procedure T1LspC9PreprocessGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  FIXTURE = '''
    unit uPpC9;

    interface

    function CurDir: string;
    procedure Other(X: TObject);
    function Twice(AValue: Integer): Integer;

    implementation

    function Twice(AValue: Integer): Integer;
    begin
      Result := AValue * 2;
    end;

    function CurDir: string;
    {$IFDEF MSWINDOWS}
    begin
      Twice(1);
    end;
    {$ENDIF}
    {$IFDEF POSIX}
    begin
      Twice(2);
    end;
    {$ENDIF}

    procedure Other(X: TObject);
    begin
      X.Free;
      Twice(3);
    end;

    end.
    ''';
  ID_TOKENS = 11;
  ID_HINTS = 12;
  ID_SYMBOLS = 13;
  ID_RENAME_DOUBLE = 14;
  ID_RENAME_CASE = 15;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  LINE_INACTIVE_FIRST = 23;
  LINE_INACTIVE_MID = 24;
  LINE_INACTIVE_LAST = 25;
  LINE_ACTIVE_BEGIN = 18;
  LINE_AFTER_BLOCK = 29;
  TOKEN_STRIDE = 5;
  CURDIR_LINE0 = 4;
  CURDIR_END_COL = 24;

type
  TLines = TList<Integer>;

  /// <summary>The ids > 10 of one session.</summary>
  TSession = class
  strict private
    FRes: TT4fRpcResult;
  public
    constructor Create(pRes: TT4fRpcResult);
    destructor Destroy; override;
    function TokenLines: TLines;
    function HintLines: TLines;
    function CurDirRanges: string;
    function CurDirOk: Boolean;
    function EditLines(pId: Integer): TLines;
    function Refusal: string;
    function RenameDoubleHasNoResult: Boolean;
  end;

constructor TSession.Create(pRes: TT4fRpcResult);
begin
  inherited Create;
  FRes:= pRes;
end;

destructor TSession.Destroy;
begin
  FRes.Free;
  inherited Destroy;
end;

function TSession.TokenLines: TLines;
begin
  Result:= TLines.Create;
  var V: TJSONValue:= FRes.ResultOf(ID_TOKENS);
  if V is TJSONObject then
  begin
    var Data: TJSONValue:= TJSONObject(V).GetValue('data');
    if Data is TJSONArray then
    begin
      var Ln: Integer:= 0;
      var K: Integer:= 0;
      while K + TOKEN_STRIDE - 1 < TJSONArray(Data).Count do
      begin
        Inc(Ln, TJSONArray(Data).Items[K].GetValue<Integer>(''));
        Result.Add(Ln + 1);
        Inc(K, TOKEN_STRIDE);
      end;
    end;
  end;
end;

function TSession.HintLines: TLines;
begin
  Result:= TLines.Create;
  var V: TJSONValue:= FRes.ResultOf(ID_HINTS);
  if V is TJSONArray then
    for var H: TJSONValue in TJSONArray(V) do
      if (H is TJSONObject) and (TJSONObject(H).GetValue('label') <> nil) and TS2.Rx(TJSONObject(H).GetValue('label').ToJSON, 'AValue') then
        Result.Add(H.GetValue<Integer>('position.line', 0) + 1);
end;

function TSession.CurDirRanges: string;
begin
  Result:= '';
  var Stack: TArray<TJSONValue>:= [FRes.ResultOf(ID_SYMBOLS)];
  while Length(Stack) > 0 do
  begin
    var V: TJSONValue:= Stack[High(Stack)];
    SetLength(Stack, Length(Stack) - 1);
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        Stack:= Stack + [E]
    else if V is TJSONObject then
    begin
      if TJSONObject(V).GetValue<string>('name', '') = 'CurDir' then
        Result:= Result + (if Result = '' then '' else ',') + Format('%d:%d-%d', [V.GetValue<Integer>('range.start.line', 0) + 1,
          V.GetValue<Integer>('range.start.character', 0), V.GetValue<Integer>('range.end.character', 0)]);
      var Ch: TJSONValue:= TJSONObject(V).GetValue('children');
      if Ch is TJSONArray then
        Stack:= Stack + [Ch];
    end;
  end;
end;

function TSession.CurDirOk: Boolean;
begin
  Result:= CurDirRanges = Format('%d:0-%d', [CURDIR_LINE0 + 1, CURDIR_END_COL]);
end;

function TSession.EditLines(pId: Integer): TLines;
begin
  Result:= TLines.Create;
  var V: TJSONValue:= FRes.ResultOf(pId);
  if V is TJSONObject then
  begin
    var Ch: TJSONValue:= TJSONObject(V).GetValue('changes');
    if Ch is TJSONObject then
      for var P: TJSONPair in TJSONObject(Ch) do
        if P.JsonValue is TJSONArray then
          for var E: TJSONValue in TJSONArray(P.JsonValue) do
            Result.Add(E.GetValue<Integer>('range.start.line', 0) + 1);
    var Dc: TJSONValue:= TJSONObject(V).GetValue('documentChanges');
    if Dc is TJSONArray then
      for var D: TJSONValue in TJSONArray(Dc) do
      begin
        var Eds: TJSONValue:= TJSONObject(D).GetValue('edits');
        if Eds is TJSONArray then
          for var E: TJSONValue in TJSONArray(Eds) do
            Result.Add(E.GetValue<Integer>('range.start.line', 0) + 1);
      end;
  end;
end;

function TSession.Refusal: string;
begin
  Result:= '';
  var E: TJSONObject:= FRes.ErrorOf(ID_RENAME_DOUBLE);
  if E <> nil then
    Result:= E.GetValue<string>('message', '');
end;

function TSession.RenameDoubleHasNoResult: Boolean;
begin
  var V: TJSONValue:= FRes.ResultOf(ID_RENAME_DOUBLE);
  Result:= (V = nil) or (V is TJSONNull);
end;

function Joined(pLines: TLines; pUnique: Boolean): string;
begin
  var Copy: TList<Integer>:= TList<Integer>.Create(pLines);
  try
    Copy.Sort;
    Result:= '';
    var Prev: Integer:= -1;
    for var N: Integer in Copy do
    begin
      if pUnique and (N = Prev) then
        Continue;
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
      Prev:= N;
    end;
  finally
    Copy.Free;
  end;
end;

function Session(pFx: TC4Fx; const pDb, pUri: string; const pExtra: array of string): TSession;
begin
  var Td: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '}';
  var Pos: string:= '"position":{"line":10,"character":9}';
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_TOKENS, 'textDocument/semanticTokens/full', Td + '}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_HINTS, 'textDocument/inlayHint', Td + ',"range":{"start":{"line":0,"character":0},"end":{"line":40,"character":0}}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_SYMBOLS, 'textDocument/documentSymbol', Td + '}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_RENAME_DOUBLE, 'textDocument/rename', Td + ',' + Pos + ',"newName":"Double"}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_RENAME_CASE, 'textDocument/rename', Td + ',' + Pos + ',"newName":"TWICE"}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
  var A: TArray<string>:= ['lsp', '--db', TT4fDb.Guard(pDb)];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TSession.Create(TT4fRpc.Script(TS2.Exe, A, Stdin, pFx.Work, True));
end;

procedure TDLT4fs2LspC9PreprocessGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2c9');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    Fx.Put('src\uPpC9.pas', FIXTURE);
    var Db: string:= Fx.P('c9.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    if not FileExists(Db) then
      raise EInOutError.Create('FATAL: fixture not indexed');
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uPpC9.pas'));
    // ---- SETUP: the fixture needs the preprocessor
    var Raw: TSession:= Session(Fx, Db, Uri, ['--no-preprocess']);
    try
      var RawTok: TLines:= Raw.TokenLines;
      var RawHint: TLines:= Raw.HintLines;
      try
        FRec.Add('raw: a semantic token on the inactive body (23-25)', RawTok.Contains(LINE_INACTIVE_FIRST) or RawTok.Contains(LINE_INACTIVE_MID) or
          RawTok.Contains(LINE_INACTIVE_LAST), 'lines=' + Joined(RawTok, True));
        FRec.Add('raw: an inlay hint on the inactive call (24)', RawHint.Contains(LINE_INACTIVE_MID), 'hints=[' + Joined(RawHint, False) + ']');
      finally
        RawTok.Free;
        RawHint.Free;
      end;
    finally
      Raw.Free;
    end;
    // ---- preprocessed (default lsp)
    var Pp: TSession:= Session(Fx, Db, Uri, []);
    try
      var Tok: TLines:= Pp.TokenLines;
      var Hint: TLines:= Pp.HintLines;
      var Cased: TLines:= Pp.EditLines(ID_RENAME_CASE);
      try
        var TD: string:= 'lines=' + Joined(Tok, True);
        FRec.Add('semantic tokens: none on the inactive body (23-25)', not (Tok.Contains(LINE_INACTIVE_FIRST) or Tok.Contains(LINE_INACTIVE_MID) or
          Tok.Contains(LINE_INACTIVE_LAST)), TD);
        FRec.Add('semantic tokens: active begin (18) kept -- POSITIVE CONTROL', Tok.Contains(LINE_ACTIVE_BEGIN), TD);
        FRec.Add('semantic tokens: begin after the block keeps line 29', Tok.Contains(LINE_AFTER_BLOCK), TD);
        FRec.Add('inlay hints: exactly lines 19 and 31 (active + after the block), not 24', Joined(Hint, False) = '19,31', 'hints=[' + Joined(Hint, False) + ']');
        FRec.Add('documentSymbol: CurDir listed once, range line 5 col 0-24', Pp.CurDirOk, 'CurDir at=[' + Pp.CurDirRanges + ']');
        var Ed: string:= 'edits=[' + Joined(Cased, False) + ']';
        FRec.Add('re-casing Twice: edits 7, 11, 19, 31 (POSITIVE CONTROL: it renames)', Joined(Cased, True) = '7,11,19,31', Ed);
        FRec.Add('re-casing Twice: never edits the inactive branch (24)', not Cased.Contains(LINE_INACTIVE_MID), Ed);
        FRec.Add('rename Twice -> Double: refused, the token in the inactive branch (24) is undecided',
          Pp.RenameDoubleHasNoResult and TS2.Rx(Pp.Refusal, ':24:\d+: refused \[no-ref-occurrence\]'), 'err=' + Pp.Refusal);
      finally
        Tok.Free;
        Hint.Free;
        Cased.Free;
      end;
    finally
      Pp.Free;
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs2LspC9PreprocessGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2LspC9PreprocessGuardTest.T1LspC9PreprocessGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspC9PreprocessGuardCheck', [
    'raw: a semantic token on the inactive body (23-25)', 'raw: an inlay hint on the inactive call (24)',
    'semantic tokens: none on the inactive body (23-25)', 'semantic tokens: active begin (18) kept -- POSITIVE CONTROL',
    'semantic tokens: begin after the block keeps line 29', 'inlay hints: exactly lines 19 and 31 (active + after the block), not 24',
    'documentSymbol: CurDir listed once, range line 5 col 0-24', 're-casing Twice: edits 7, 11, 19, 31 (POSITIVE CONTROL: it renames)',
    're-casing Twice: never edits the inactive branch (24)', 'rename Twice -> Double: refused, the token in the inactive branch (24) is undecided']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2LspC9PreprocessGuardTest);

end.
