unit DLT.T4fs4.LspPreprocessGuard;

/// <summary>Twin of run_lsp_preprocess_guard.ps1: the LSP's publishDiagnostics must lint the PREPROCESSED text exactly as `lint` does (owner
/// report 2026-10-26: a routine with two {$IFDEF} alternative bodies was published as parser-error by `lsp`, 0 by `lint`). SETUP: the fixture
/// needs the preprocessor (`lint --no-preprocess` reports parser-error, `lint` none); per fixture alt-bodies and dead-error (garbage in the
/// inactive POSIX branch) publish 0 parser-error, live-error (the same garbage in the active branch) publishes at least one (positive control),
/// each with line parity against `lint --json`; a with-statement after the {$IFDEF} block keeps its line (26).</summary>
/// <remarks>9 tests, 1:1 with the runner's Check lines. Three scripted `lsp` sessions WITHOUT --db (as the runner; DRAGLINT_CONTEXT_DEFAULTS
/// points at a missing scratch file) plus CLI `lint --json`. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_preprocess_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspPreprocessGuardTest = class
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
    procedure T1LspPreprocessGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Classes,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_NOPP = 'lint --no-preprocess reports parser-error on the alternative bodies';
  ID_PP = 'lint (preprocessed) reports none';
  ID_WITH = 'with-statement published on line 26';
  NO_PUBLISH = 'NO-PUBLISH';
  GOOD = '  Result := ''C:\'';';
  GARBAGE = '  Result := := ) ;';

/// <summary>The runners' New-Fixture: the 29-line unit with a Windows and a POSIX body; line 26 holds a with-statement AFTER the {$IFDEF} block.</summary>
function NewFixture(pFx: TC4Fx; const pName, pWinBody, pPosixBody: string): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Add('unit uPp;');
    L.Add('');
    L.Add('interface');
    L.Add('');
    L.Add('function CurDir: string;');
    L.Add('procedure Other(X: TObject);');
    L.Add('');
    L.Add('implementation');
    L.Add('');
    L.Add('function CurDir: string;');
    L.Add('{$IFDEF MSWINDOWS}');
    L.Add('begin');
    L.Add(pWinBody);
    L.Add('end;');
    L.Add('{$ENDIF}');
    L.Add('{$IFDEF POSIX}');
    L.Add('begin');
    L.Add(pPosixBody);
    L.Add('end;');
    L.Add('{$ENDIF}');
    L.Add('');
    L.Add('procedure Other(X: TObject);');
    L.Add('begin');
    L.Add('  X.Free;');
    L.Add('  X := nil;');
    L.Add('  with X do Free;');
    L.Add('end;');
    L.Add('');
    L.Add('end.');
    pFx.Put(pName + '\uPp.pas', L.Text);
  finally
    L.Free;
  end;
  Result:= pFx.P(pName + '\uPp.pas');
end;

/// <summary>The runners' LspLines: lines (1-based, joined with ',') of the LAST publishDiagnostics for the file, for one rule; 'NO-PUBLISH' when none.</summary>
function LspLines(pFx: TC4Fx; const pFile, pRule: string): string;
begin
  var Uri: string:= TS4.Uri(pFile);
  var R: TT4fRpcResult:= TS4.Lsp(pFx, [], TS4.Hdr + TS4.Open(Uri, pFx.Text(pFile.Substring(pFx.Work.Length + 1))) + TS4.Tail(99));  // dl:ok large-magic-number@179e, magic-literal@179e -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  try
    if Length(R.Notifications('textDocument/publishDiagnostics')) = 0 then
      Exit(NO_PUBLISH);
    Result:= '';
    for var D: TJSONObject in TS4.LastDiags(R, '') do
    try
      if D.GetValue<string>('code', '') = pRule then
        Result:= Result + (if Result = '' then '' else ',') + IntToStr(D.GetValue<Integer>('range.start.line', 0) + 1);
    finally
      D.Free;
    end;
  finally
    R.Free;
  end;
end;

/// <summary>The runners' CliLines: `lint pFile --json [pExtra]` (a bare array, field start_line) filtered to pRule; lines joined with ','.</summary>
function CliLines(pFx: TC4Fx; const pFile, pRule: string; const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['lint', pFile, '--json'];
  for var E: string in pExtra do
    A:= A + [E];
  Result:= '';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TS2.Txt(pFx, A));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if V.GetValue<string>('rule', '') = pRule then
          Result:= Result + (if Result = '' then '' else ',') + IntToStr(V.GetValue<Integer>('start_line', 0));
  finally
    J.Free;
  end;
end;

procedure TDLT4fs4LspPreprocessGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4pp');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["with-statement"] }'); { OFF by default since 2.12 }
    var Alt: string:= NewFixture(Fx, 'alt', GOOD, GOOD);
    var Dead: string:= NewFixture(Fx, 'dead', GOOD, GARBAGE);
    var Live: string:= NewFixture(Fx, 'live', GARBAGE, GOOD);
    var Raw: string:= CliLines(Fx, Alt, 'parser-error', ['--no-preprocess']);
    FRec.Add(ID_NOPP, Raw <> '', 'cli=[' + Raw + ']');
    var Pre: string:= CliLines(Fx, Alt, 'parser-error', []);
    FRec.Add(ID_PP, Pre = '', 'cli=[' + Pre + ']');
    var Names: TArray<string>:= ['alt-bodies', 'dead-error (inactive branch)', 'live-error (POSITIVE CONTROL)'];
    var Files: TArray<string>:= [Alt, Dead, Live];
    for var I: Integer:= 0 to 2 do
    begin
      var Lsp: string:= LspLines(Fx, Files[I], 'parser-error');
      var Cli: string:= CliLines(Fx, Files[I], 'parser-error', []);
      var Det: string:= 'lsp=[' + Lsp + '] cli=[' + Cli + ']';
      var CountOk: Boolean:= (if I < 2 then Lsp = '' else (Lsp <> '') and (Lsp <> NO_PUBLISH));
      FRec.Add(Names[I] + ' : parser-error count', CountOk, Det);
      FRec.Add(Names[I] + ' : parity with lint --json', Lsp = Cli, Det);
    end;
    var W: string:= LspLines(Fx, Alt, 'with-statement');
    FRec.Add(ID_WITH, W = '26', 'lsp=[' + W + ']');
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspPreprocessGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspPreprocessGuardTest.T1LspPreprocessGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspPreprocessGuardCheck', [ID_NOPP, ID_PP,
    'alt-bodies : parser-error count', 'alt-bodies : parity with lint --json',
    'dead-error (inactive branch) : parser-error count', 'dead-error (inactive branch) : parity with lint --json',
    'live-error (POSITIVE CONTROL) : parser-error count', 'live-error (POSITIVE CONTROL) : parity with lint --json', ID_WITH]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspPreprocessGuardTest);

end.
