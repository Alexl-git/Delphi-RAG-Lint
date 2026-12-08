unit DLT.T4fs3.LspHoverDirectivesNoDocGuard;

/// <summary>Twin of run_lsp_hover_directives_no_doc_guard.ps1: the LSP hover of an UNDOCUMENTED `procedure VirtStd; virtual; stdcall;` carries the Directives line (the index holds it: PREMISE via CLI hover), an undocumented Plain does not, a documented symbol still does, and a merged multi-overload hover prints no Directives block (facts only for exactly one symbol).</summary>
/// <remarks>Same 9 checks as the runner (1:1). The runner's five one-hover LSP sessions (each with a didOpen of the file text) are folded into ONE scripted session with the same didOpen followed by the five hovers (ids 11..15); the hovers are independent. Spawned private engine on a scratch fixture DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_hover_directives_no_doc_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspHoverDirectivesNoDocGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the CLI call and the session once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspHoverDirectivesNoDocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Src =
    'unit uHovNoDoc;'#10#10'interface'#10#10'type'#10'  TKit = class(TObject)'#10'  public'#10'    procedure VirtStd; virtual; stdcall;'#10'    procedure Plain;'#10 +
    '    /// <summary>A documented virtual routine.</summary>'#10'    procedure Documented; virtual;'#10'    procedure Ovl(A: Integer); overload; virtual; stdcall;'#10 +
    '    procedure Ovl(const S: string); overload; virtual; stdcall;'#10'  end;'#10#10'implementation'#10#10'procedure TKit.VirtStd;'#10'begin'#10'end;'#10#10 +
    'procedure TKit.Plain;'#10'begin'#10'end;'#10#10'procedure TKit.Documented;'#10'begin'#10'end;'#10#10'procedure TKit.Ovl(A: Integer);'#10'begin'#10'end;'#10#10 +
    'procedure TKit.Ovl(const S: string);'#10'begin'#10'end;'#10#10'end.'#10;

/// <summary>A hover request at the first line containing pNeedle, character = index of pWord + 1.</summary>
function Hover(const pUri, pNeedle, pWord: string): TT4fLspReq;
begin
  var Ln: Integer:= TT4s1.Line0(Src, pNeedle);
  Result:= TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(pUri, Ln, TT4s1.LineAt(Src, Ln).IndexOf(pWord) + 1));
end;

/// <summary>The markdown of a hover answer: '' for a null result, '&lt;NO REPLY&gt;' when none came.</summary>
function Md(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= (if pR.Response(pId) = nil then '<NO REPLY>' else TT4s1.Str(pR.ResultOf(pId), 'contents.value'));
end;

procedure TDLT4fs3LspHoverDirectivesNoDocGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-hdn');
  try
    Fx.Put('src\uHovNoDoc.pas', Src);
    FRec.Add('index exits 0', TT4s1.Idx(Fx, Fx.P('src'), '') = 0);
    var Cli: string:= TT3.Go(Fx, ['hover', '--qname', 'uHovNoDoc.TKit.VirtStd', '--db', TT4fDb.Guard(Fx.Db), '--format', 'md']).StdOut;
    FRec.Add('CLI hover on V prints Directives: virtual; stdcall', Cli.Contains('Directives: virtual; stdcall'), 'got: [' + Cli + ']');
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uHovNoDoc.pas'));
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [
      TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' +
        TT4fRpc.JStr(TFile.ReadAllText(Fx.P('src\uHovNoDoc.pas'), TEncoding.ASCII)) + '}}'),
      Hover(Uri, 'procedure VirtStd; virtual; stdcall;', 'VirtStd;'),
      Hover(Uri, 'procedure Plain;', 'Plain'),
      Hover(Uri, 'procedure Documented; virtual;', 'Documented'),
      Hover(Uri, 'procedure Ovl(A: Integer);', 'Ovl'),
      Hover(Uri, 'procedure Ovl(const S: string);', 'Ovl')]);
    try
      var Hv: string:= Md(R, 11);  // dl:ok magic-literal@11c3 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('LSP hover on undocumented V contains Directives: virtual; stdcall', Hv.Contains('Directives: virtual; stdcall'), 'got: [' + Hv + ']');
      FRec.Add('LSP hover on V still names the symbol (control: reply is a real hover)', Hv.Contains('TKit.VirtStd'), 'got: [' + Hv + ']');
      var Hp: string:= Md(R, 12);  // dl:ok magic-literal@1308 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('NEGATIVE: hover on Plain has NO Directives:', Hp.Contains('TKit.Plain') and not Hp.Contains('Directives:'), 'got: [' + Hp + ']');
      var Hd: string:= Md(R, 13);  // dl:ok magic-literal@571f -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('POSITIVE: documented symbol still shows Directives: virtual', Hd.Contains('Directives: virtual'), 'got: [' + Hd + ']');
      var Ho: string:= Md(R, 14);  // dl:ok magic-literal@4a30 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('T5 CONTROL: hover on the overloaded name is a real hover (names TKit.Ovl)', Ho.Contains('TKit.Ovl'), 'got: [' + Ho + ']');
      FRec.Add('T5 multi-overload hover has NO Directives: block (facts only for exactly one symbol)', not Ho.Contains('Directives:'), 'got: [' + Ho + ']');
      var Ho2: string:= Md(R, 15);  // dl:ok magic-literal@edb3 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('T5 hover on the second overload also has NO Directives: block', Ho2.Contains('TKit.Ovl') and not Ho2.Contains('Directives:'), 'got: [' + Ho2 + ']');
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspHoverDirectivesNoDocGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspHoverDirectivesNoDocGuardTest.T1LspHoverDirectivesNoDocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspHoverDirectivesNoDocCheck', ['index exits 0', 'CLI hover on V prints Directives: virtual; stdcall',
    'LSP hover on undocumented V contains Directives: virtual; stdcall', 'LSP hover on V still names the symbol (control: reply is a real hover)',
    'NEGATIVE: hover on Plain has NO Directives:', 'POSITIVE: documented symbol still shows Directives: virtual',
    'T5 CONTROL: hover on the overloaded name is a real hover (names TKit.Ovl)', 'T5 multi-overload hover has NO Directives: block (facts only for exactly one symbol)',
    'T5 hover on the second overload also has NO Directives: block']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspHoverDirectivesNoDocGuardTest);

end.
