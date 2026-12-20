unit DLT.V171renlsp.NonAscii;

/// <summary>Renames that start from a position behind non-ASCII text on the line. A lint finding and an editor both give
/// the CHARACTER column; read as a UTF-8 byte column it names an identifier further left. `lint-all --fix` must rename the
/// parameter or local the finding names, and the LSP must answer character ranges.</summary>
/// <remarks>Each fixture unit is written as UTF-8 with a BOM or as Windows-1252. The compile gate is off for the run
/// (DRAGLINT_RENAME_TEST_UNGATED): the asserts read the written text. Category v171renlsp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Naming fixes and LSP rename on lines with non-ASCII text.</summary>
  [TestFixture]
  [Category('v171renlsp')]
  TDLT171RenLspNonAsciiTest = class
  strict private
    FFx: TC4Fx;
    function Fix(const pRule: string; const pLines: array of string; pAnsi: Boolean): string;
  public
    /// <summary>A scratch folder, and the compile gate off.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees the scratch folder and restores the gate.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A method's parameters behind a non-ASCII comment are renamed in the declaration, the implementation header
    /// and the body.</summary>
    /// <param name="pAnsi">True: the unit is Windows-1252; False: UTF-8 with a BOM.</param>
    [Test]
    [TestCase('Utf8', 'False')]
    [TestCase('Ansi', 'True')]
    procedure MethodParamsRenamed(const pAnsi: Boolean);
    /// <summary>Control: the same unit without non-ASCII text.</summary>
    [Test] procedure AsciiControl;
    /// <summary>local-field-prefix renames the local it names, not the one whose byte column equals the finding's
    /// character column.</summary>
    [Test] procedure NamedLocalRenamed;
    /// <summary>The collision guard finds the parameter behind non-ASCII text: an existing local of the new name stops
    /// the fix.</summary>
    [Test] procedure CollisionStillStops;
    /// <summary>An override's parameters stay: the contract check finds the parameter behind non-ASCII text.</summary>
    [Test] procedure OverrideDeclined;
    /// <summary>A nested routine that declares the name as the second one of its `var a, b: T` hides the outer
    /// parameter; its uses are left alone.</summary>
    [Test] procedure NestedSecondNameShadows;
    /// <summary>textDocument/rename on a field behind non-ASCII text answers the field's character ranges.</summary>
    [Test] procedure LspRangesAreCharacters;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4f.Common;

const
  UNGATED    = 'DRAGLINT_RENAME_TEST_UNGATED';
  UML        = '{'#$00C4#$00D6#$00DC'} ';  // three characters, six UTF-8 bytes
  CFG        = '{ "naming": { "param_prefix": "p" } }';
  ANSI_CP    = 1252;
  RULE_PARAM = 'param-name-prefix';
  RULE_LOCAL = 'local-field-prefix';
  LSP_ID     = 11;
  LSP_STOP   = 2;
  FIELD_LINE = 4;   // 0-based line of the field in the LSP unit
  USE_LINE   = 12;  // 0-based line of its use

procedure TDLT171RenLspNonAsciiTest.Setup;
begin
  FFx:= TC4Fx.Create('v171renlsp');
  SetEnvironmentVariable(UNGATED, '1');
end;

procedure TDLT171RenLspNonAsciiTest.TearDown;
begin
  SetEnvironmentVariable(UNGATED, nil);
  FreeAndNil(FFx);
end;

/// <summary>Writes pLines as src\uNa.pas, indexes it, runs one rule's fix and returns the unit's text with LF ends.</summary>
function TDLT171RenLspNonAsciiTest.Fix(const pRule: string; const pLines: array of string; pAnsi: Boolean): string;
begin
  var Dir: string:= FFx.P('src');
  TDirectory.CreateDirectory(Dir);
  var Pas: string:= TPath.Combine(Dir, 'uNa.pas');
  var Enc: TEncoding:= (if pAnsi then TEncoding.GetEncoding(ANSI_CP) else TUTF8Encoding.Create(True));
  try
    TFile.WriteAllText(Pas, string.Join(#13#10, pLines) + #13#10, Enc);
    FFx.Put('lint.json', CFG);
    FFx.Run(['index', Dir, '--db', FFx.P('na.sqlite')]);
    FFx.Run(['lint-all', '--db', FFx.P('na.sqlite'), '--config', FFx.P('lint.json'), '--rule', pRule, '--fix', '--apply', '--quiet']);
    Result:= TFile.ReadAllText(Pas, Enc).Replace(#13#10, #10);
  finally
    Enc.Free;
  end;
end;

function MethodUnit(const pBefore: string): TArray<string>;
begin
  Result:= ['unit uNa;', 'interface', 'type', '  TA = class', '  public', '    function Go(' + pBefore + 'aa, bb: Integer): Integer;', '  end;',
    'implementation', 'function TA.Go(' + pBefore + 'aa, bb: Integer): Integer;', 'begin', '  ' + pBefore + 'Result:= aa * 10 + bb;', 'end;', 'end.'];
end;

procedure CheckMethod(const pText, pBefore: string);
begin
  Assert.Contains(pText, '    function Go(' + pBefore + 'pAa, pBb: Integer): Integer;');
  Assert.Contains(pText, 'function TA.Go(' + pBefore + 'pAa, pBb: Integer): Integer;');
  Assert.Contains(pText, pBefore + 'Result:= pAa * 10 + pBb;');
end;

procedure TDLT171RenLspNonAsciiTest.MethodParamsRenamed(const pAnsi: Boolean);
begin
  CheckMethod(Fix(RULE_PARAM, MethodUnit(UML), pAnsi), UML);
end;

procedure TDLT171RenLspNonAsciiTest.AsciiControl;
begin
  CheckMethod(Fix(RULE_PARAM, MethodUnit('{AOU} '), False), '{AOU} ');
end;

procedure TDLT171RenLspNonAsciiTest.NamedLocalRenamed;
begin
  var Text: string:= Fix(RULE_LOCAL, ['unit uNa;', 'interface', 'function Go: Integer;', 'implementation', 'function Go: Integer;', 'var',
    '  ' + UML + 'x, FLoc, y: Integer;', 'begin', '  x:= 1; y:= 2; ' + UML + 'FLoc:= 3;', '  Result:= FLoc + x + y;', 'end;', 'end.'], False);
  Assert.Contains(Text, UML + 'x, Loc, y: Integer;');
  Assert.Contains(Text, '  x:= 1; y:= 2; ' + UML + 'Loc:= 3;');
  Assert.Contains(Text, 'Result:= Loc + x + y;');
end;

procedure TDLT171RenLspNonAsciiTest.CollisionStillStops;
begin
  var Text: string:= Fix(RULE_PARAM, ['unit uNa;', 'interface', 'implementation', 'function Go(' + UML + 'xv: Integer): Integer;', 'var',
    '  pXv: Integer;', 'begin', '  Result:= xv;', 'end;', 'end.'], False);
  Assert.Contains(Text, 'Go(' + UML + 'xv: Integer)');
  Assert.Contains(Text, 'Result:= xv;');
end;

procedure TDLT171RenLspNonAsciiTest.OverrideDeclined;
begin
  var Text: string:= Fix(RULE_PARAM, ['unit uNa;', 'interface', 'type', '  TA = class', '  public', '    procedure Go(' + UML + 'xv: Integer); virtual;',
    '    procedure Hi(' + UML + 'xv: Integer);', '  end;', 'implementation', 'procedure TA.Go(' + UML + 'xv: Integer);', 'begin', 'end;',
    'procedure TA.Hi(' + UML + 'xv: Integer);', 'begin', 'end;', 'end.'], False);
  Assert.Contains(Text, '    procedure Go(' + UML + 'xv: Integer); virtual;');
  Assert.Contains(Text, 'procedure TA.Go(' + UML + 'xv: Integer);');
  Assert.Contains(Text, 'procedure TA.Hi(' + UML + 'pXv: Integer);', 'control: the static method beside it is renamed');
end;

procedure TDLT171RenLspNonAsciiTest.NestedSecondNameShadows;
begin
  var Text: string:= Fix(RULE_PARAM, ['unit uNa;', 'interface', 'implementation', 'function Go(xv: Integer): Integer;', '  function Inner: Integer;',
    '  var', '    a, xv: Integer;', '  begin', '    a:= 1; xv:= 2; Result:= a + xv;', '  end;', 'begin', '  Result:= xv + Inner;', 'end;', 'end.'], False);
  Assert.Contains(Text, 'function Go(pXv: Integer): Integer;');
  Assert.Contains(Text, '    a, xv: Integer;');
  Assert.Contains(Text, '    a:= 1; xv:= 2; Result:= a + xv;');
  Assert.Contains(Text, '  Result:= pXv + Inner;');
end;

/// <summary>The start..end characters of every edit on 0-based line pLine, as `s-e` joined by `,`.</summary>
function RangesOn(const pResult: TJSONValue; pLine: Integer): string;
begin
  Result:= '';
  for var Pair: TJSONPair in ((pResult as TJSONObject).GetValue('changes') as TJSONObject) do
    for var Edit: TJSONValue in (Pair.JsonValue as TJSONArray) do
      if Edit.GetValue<Integer>('range.start.line') = pLine then
        Result:= Result + (if Result = '' then '' else ',')
          + Format('%d-%d', [Edit.GetValue<Integer>('range.start.character'), Edit.GetValue<Integer>('range.end.character')]);
end;

procedure TDLT171RenLspNonAsciiTest.LspRangesAreCharacters;
const
  NAME = 'Count';
begin
  var Lines: TArray<string>:= ['unit uNa;', 'interface', 'type', '  TA = class', '    ' + UML + 'Count: Integer;', '    procedure Go;', '  end;', 'implementation',
    '', 'procedure TA.Go;', 'begin', '', '  ' + UML + 'Count:= 1;', 'end;', 'end.'];
  Fix(RULE_PARAM, Lines, False);  // writes and indexes the unit; nothing in it for the rule
  var DeclCol: Integer:= Lines[FIELD_LINE].IndexOf(NAME);
  var UseCol: Integer:= Lines[USE_LINE].IndexOf(NAME);
  var SIn: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))
    + TT4fRpc.Frame(TT4fRpc.Msg(LSP_ID, 'textDocument/rename', Format('{"textDocument":{"uri":%s},"position":{"line":%d,"character":%d},"newName":"Tally"}',
      [TT4fRpc.JStr(TT4fRpc.FileUri(FFx.P('src\uNa.pas'))), USE_LINE, UseCol])))
    + TT4fRpc.Frame(TT4fRpc.Msg(LSP_STOP, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
  var Sess: TT4fRpcResult:= TT4fRpc.Script(TDLPaths.EngineExe, ['lsp', '--db', FFx.P('na.sqlite')], SIn, FFx.Work, True);
  try
    var Res: TJSONValue:= Sess.ResultOf(LSP_ID);
    Assert.IsTrue(Res is TJSONObject, 'no rename result: ' + Sess.Proc.StdOut);
    Assert.AreEqual(Format('%d-%d', [DeclCol, DeclCol + Length(NAME)]), RangesOn(Res, FIELD_LINE));
    Assert.AreEqual(Format('%d-%d', [UseCol, UseCol + Length(NAME)]), RangesOn(Res, USE_LINE));
  finally
    Sess.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT171RenLspNonAsciiTest);

end.