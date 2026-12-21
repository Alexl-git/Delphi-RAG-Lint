unit DLT.V210f12.Preview;

/// <summary>`change-signature --preview-json` (2.1 F12 wires the verb to refactor-preview/1, the contract of F01): what the IDE
/// dialog runs for Preview and then applies by the preview's apply_cmd.</summary>
/// <remarks>The shared fixture is only previewed against; the apply test writes in its own fixture folder. Category v210f12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>change-signature --preview-json.</summary>
  [TestFixture]
  [Category('v210f12')]
  TDLV210f12PreviewTest = class
  strict private
    FFx: TT4e7Fx;
    function Preview(const pFlags: array of string): TC4Res;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the fixture.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>An add previews as refactor-preview/1: exit 0, the two files with hunks, apply_cmd = the typed line with --apply; nothing written.</summary>
    [Test] procedure AddPreviewsHunksAndWritesNothing;
    /// <summary>The preview's hunk is the text --apply writes (call site and declaration).</summary>
    [Test] procedure PreviewIsWhatApplyWrites;
    /// <summary>A refusal is a preview with refused.code and no files, exit 2; the same call without the blocker previews (positive control).</summary>
    [Test] procedure RefusalIsAPreviewWithCode;
    /// <summary>Reorder and remove preview too (the other two operations of the dialog).</summary>
    [Test] procedure ReorderAndRemovePreview;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash;

const
  CRLF = #13#10;
  DPR = 'program cs;' + CRLF + CRLF + 'uses' + CRLF + '  uCsLib in ''uCsLib.pas'',' + CRLF +
    '  uCsUse in ''uCsUse.pas'';' + CRLF + CRLF + 'begin' + CRLF + '  UseAll;' + CRLF + 'end.' + CRLF;
  LIB = 'unit uCsLib;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF + '  TCalc = class' + CRLF +
    '  public' + CRLF + '    function Scale(A: Integer): Integer;' + CRLF +
    '    function Mix(A, B: Integer; C: Integer): Integer;' + CRLF +
    '    function Pair(const S: string; N: Integer): string;' + CRLF + '  end;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF +
    'function TCalc.Scale(A: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A * 2;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Mix(A, B: Integer; C: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A + B;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Pair(const S: string; N: Integer): string;' + CRLF + 'begin' + CRLF + '  Result := S;' + CRLF + 'end;' + CRLF + CRLF +
    'end.' + CRLF;
  USE = 'unit uCsUse;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'procedure UseAll;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF + 'uses' + CRLF + '  uCsLib;' + CRLF + CRLF + 'procedure UseAll;' + CRLF + 'var' + CRLF +
    '  C: TCalc;' + CRLF + 'begin' + CRLF + '  C := TCalc.Create;' + CRLF + '  Writeln(C.Scale(3));' + CRLF +
    '  Writeln(C.Mix(1, 2, 3));' + CRLF + '  Writeln(C.Pair(''a'', 1));' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;

procedure Fixture(pFx: TT4e7Fx);
begin
  pFx.Put('cs\cs.dpr', DPR);
  pFx.Put('cs\uCsLib.pas', LIB);
  pFx.Put('cs\uCsUse.pas', USE);
  var Ix:= pFx.IndexProj(pFx.P('cs\cs.dpr'), pFx.P('cs.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
end;

{ All hunk texts of the preview, one string. }
function HunkText(const pDoc: TJSONValue): string;
begin
  Result:= '';
  for var F in pDoc.GetValue<TJSONArray>('files') do
    for var H in TJSONObject(F).GetValue<TJSONArray>('hunks') do
      Result:= Result + TJSONObject(H).GetValue<string>('text') + #10;
end;

procedure TDLV210f12PreviewTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210f12');
  Fixture(FFx);
end;

procedure TDLV210f12PreviewTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV210f12PreviewTest.Preview(const pFlags: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['change-signature', '--db', FFx.P('cs.sqlite')];
  for var F in pFlags do Args:= Args + [F];
  Result:= FFx.Run(Args + ['--preview-json']);
end;

procedure TDLV210f12PreviewTest.AddPreviewsHunksAndWritesNothing;
begin
  var Before:= THashSHA2.GetHashStringFromFile(FFx.P('cs\uCsUse.pas')) + THashSHA2.GetHashStringFromFile(FFx.P('cs\uCsLib.pas'));
  var R:= Preview(['--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsNotNull(R.J, R.Out);
  Assert.AreEqual('refactor-preview/1', R.J.GetValue<string>('schema'), R.Out);
  Assert.AreEqual('change-signature', R.J.GetValue<string>('verb'), R.Out);
  Assert.AreEqual(2, R.J.GetValue<TJSONArray>('files').Count, R.Out);
  var Cmd:= R.J.GetValue<string>('apply_cmd');
  Assert.Contains(Cmd, 'change-signature', Cmd);
  Assert.Contains(Cmd, '--apply', Cmd);
  Assert.IsFalse(Cmd.Contains('--preview-json'), Cmd);
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(FFx.P('cs\uCsUse.pas')) + THashSHA2.GetHashStringFromFile(FFx.P('cs\uCsLib.pas')),
    'a preview writes nothing');
end;

procedure TDLV210f12PreviewTest.PreviewIsWhatApplyWrites;
begin
  var Fx:= TT4e7Fx.Create('v210f12-apply');
  try
    Fixture(Fx);
    var P:= Fx.Run(['change-signature', '--db', Fx.P('cs.sqlite'), '--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1',
      '--preview-json']);
    Assert.AreEqual(0, P.Code, P.Out);
    var Hunks:= HunkText(P.J);
    Assert.Contains(Hunks, '+  Writeln(C.Scale(3, 1));', Hunks);
    Assert.Contains(Hunks, '+    function Scale(A: Integer; pFactor: Integer): Integer;', Hunks);
    var A:= Fx.Run(['change-signature', '--db', Fx.P('cs.sqlite'), '--name', 'uCsLib.TCalc.Scale', '--add', 'pFactor: Integer=1',
      '--apply', '--no-compile-gate', '--no-backup', '--project', Fx.P('cs\cs.dpr')]);
    Assert.AreEqual(0, A.Code, A.Out);
    Assert.Contains(TFile.ReadAllText(Fx.P('cs\uCsUse.pas')), '  Writeln(C.Scale(3, 1));', 'applied call site');
    Assert.Contains(TFile.ReadAllText(Fx.P('cs\uCsLib.pas')), '    function Scale(A: Integer; pFactor: Integer): Integer;', 'applied declaration');
  finally
    Fx.Free;
  end;
end;

procedure TDLV210f12PreviewTest.RefusalIsAPreviewWithCode;
begin
  var R:= Preview(['--name', 'uCsLib.TCalc.Mix', '--remove', 'A']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsNotNull(R.J, R.Out);
  Assert.AreEqual('param-read', R.J.GetValue<string>('refused.code'), R.Out);
  Assert.AreEqual(0, R.J.GetValue<TJSONArray>('files').Count, R.Out);
  { control: the parameter nobody reads previews }
  R:= Preview(['--name', 'uCsLib.TCalc.Mix', '--remove', 'C']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.J.GetValue<TJSONArray>('files').Count > 0, R.Out);
  var Refused: TJSONValue;
  Assert.IsFalse(R.J.TryGetValue<TJSONValue>('refused', Refused), 'control: no refusal ' + R.Out);
end;

procedure TDLV210f12PreviewTest.ReorderAndRemovePreview;
begin
  var R:= Preview(['--name', 'uCsLib.TCalc.Pair', '--order', 'N,S']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(HunkText(R.J), '+  Writeln(C.Pair(1, ''a''));', R.Out);
  R:= Preview(['--name', 'uCsLib.TCalc.Mix', '--remove', 'C']);
  Assert.Contains(HunkText(R.J), '+  Writeln(C.Mix(1, 2));', R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210f12PreviewTest);

end.
