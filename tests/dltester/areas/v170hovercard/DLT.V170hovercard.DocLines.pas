unit DLT.V170hovercard.DocLines;

/// <summary>Lane HOVERCARD (1.70): the plugin's TDragLintHoverModel gains DocLines, read from the hover JSON key
/// "doc_lines" by ParseHoverModelJson, and RenderModel draws a doc section right after the signature title.</summary>
/// <remarks>Source-text pins: ParseHoverModelJson lives in DragLint.Plugin.Editor and RenderModel is a form method, and both
/// units need the IDE's ToolsAPI (DockForm, designide), so neither can be linked into a console harness without the IDE
/// (tried: dcc64 stops at ToolsAPI's DockForm). The code is compiled by the plugin BPL build; the live card is an Autopilot
/// step. Category v170hovercard.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The plugin reads doc_lines into the model and renders it.</summary>
  [TestFixture]
  [Category('v170hovercard')]
  TDLTV170HovercardDocLinesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Reads the two plugin units once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V170HovercardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  IDS: array[0..7] of string = (
    'r3 TDragLintHoverModel declares DocLines as TArray<string>',
    'm1 ParseHoverModelJson reads the doc_lines array into AModel.DocLines',
    'm2 the read is guarded: a missing doc_lines key leaves DocLines empty (model starts Default)',
    'm3 each doc line is read as its string value',
    'r1 RenderModel draws the doc section after the signature title and before PARAMETERS',
    'r2 RenderModel draws no doc section for empty DocLines (guarded by Length > 0)',
    'r4 the doc section has a DocInsight comment on the field',
    'r5 control: the existing Facts read is still there');

function Src(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\' + pFile));
end;

procedure TDLTV170HovercardDocLinesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Hf: string:= Src('DragLint.Plugin.HoverForm.pas');
  var Ed: string:= Src('DragLint.Plugin.Editor.pas');
  FRec.Add(IDS[0], C4Rx(Hf, 'DocLines\s*:\s*TArray<string>'), 'record field');
  var Parse: string:= TRegEx.Match(Ed, 'function ParseHoverModelJson\(const AObj[\s\S]*?\nend;').Value;
  FRec.Add(IDS[1], C4Rx(Parse, 'TryGetValue<TJSONArray>\(''doc_lines'',\s*\w+\)') and C4Rx(Parse, 'AModel\.DocLines'), 'parse body: ' + Length(Parse).ToString);
  FRec.Add(IDS[2], C4Rx(Parse, 'SetLength\(AModel\.DocLines,\s*0\)') and C4Rx(Parse, 'AModel:= Default\(TDragLintHoverModel\)'), 'reset');
  FRec.Add(IDS[3], C4Rx(Parse, 'AModel\.DocLines\[\w+\]\s*:=') and C4Rx(Parse, 'TJSONString'), 'per-item read');
  var Body: string:= TRegEx.Match(Hf, 'procedure TDragLintHoverForm\.RenderModel[\s\S]*?\(2\) Parameters').Value;
  var PDoc: Integer:= Body.IndexOf('AModel.DocLines');
  FRec.Add(IDS[4], (PDoc > 0) and (PDoc > Body.IndexOf('EmitSignatureHeader(AModel.Signature')), 'pos=' + PDoc.ToString);
  FRec.Add(IDS[5], C4Rx(Body, 'if Length\(AModel\.DocLines\) > 0 then'), 'guard');
  FRec.Add(IDS[6], C4Rx(Hf, '(?s)///[^\r\n]*\r?\n[^\r\n]*DocLines\s*:\s*TArray<string>') or C4Rx(Hf, '\{[^}]*doc_lines[^}]*\}\s*\r?\n\s*DocLines'), 'comment above the field');
  FRec.Add(IDS[7], C4Rx(Parse, 'TryGetValue<TJSONArray>\(''facts'''), 'facts');
end;

procedure TDLTV170HovercardDocLinesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV170HovercardDocLinesTest.V170HovercardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V170HovercardCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV170HovercardDocLinesTest);

end.