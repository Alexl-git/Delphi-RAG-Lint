unit DLT.T4fs3.LspHoverCalledFromGuard;

/// <summary>Twin of run_lsp_hover_called_from_guard.ps1: the LSP hover card (and `hover --format md`) renders one 'Called from:' line naming both callers for an undocumented and a documented routine, none for a routine nobody calls, never a doubled line when the doc block already holds it, and the draglint/hoverBundle model facts do NOT gain the line (the popup has its own resolvedCallers grid).</summary>
/// <remarks>Same 11 checks as the runner (1:1). One scripted session (ids 11..15: four hovers and a hoverBundle) plus two spawned CLI `hover --qname` calls against a scratch fixture DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_hover_called_from_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspHoverCalledFromGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the session and the CLI calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspHoverCalledFromCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  Src =
    'unit uCf;'#10#10'interface'#10#10'type'#10'  TWorker = class'#10'  public'#10'    procedure Target;'#10 +
    '    /// <summary>A documented routine with two callers.</summary>'#10'    procedure DocTarget;'#10'    procedure Lonely;'#10 +
    '    /// <summary>Its block was already written by document --apply.</summary>'#10'    /// <remarks>'#10'    /// <para>Called from: uCf.TWorker.CallerA (uCf.pas)</para>'#10 +
    '    /// </remarks>'#10'    procedure Applied;'#10'    procedure CallerA;'#10'    procedure CallerB;'#10'  end;'#10#10'implementation'#10#10 +
    'procedure TWorker.Target;'#10'begin'#10'end;'#10#10'procedure TWorker.DocTarget;'#10'begin'#10'end;'#10#10'procedure TWorker.Lonely;'#10'begin'#10'end;'#10#10 +
    'procedure TWorker.Applied;'#10'begin'#10'end;'#10#10'procedure TWorker.CallerA;'#10'begin'#10'  Target;'#10'  DocTarget;'#10'  Applied;'#10'end;'#10#10 +
    'procedure TWorker.CallerB;'#10'begin'#10'  Target;'#10'  DocTarget;'#10'end;'#10#10'end.'#10;

/// <summary>The hover position of the routine named pWord on the line matching pPattern: line, character = index of the word + 1.</summary>
function PosOf(const pPattern, pWord: string): string;
begin
  var Ln: Integer:= TT4s3.LineRx(Src, pPattern);
  Result:= '{"line":' + IntToStr(Ln) + ',"character":' + IntToStr(TT4s1.LineAt(Src, Ln).IndexOf(pWord) + 1) + '}';
end;

/// <summary>The markdown of a hover answer ('' when none).</summary>
function HoverMd(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= TT4s1.Str(pR.ResultOf(pId), 'contents.value');
end;

/// <summary>The lines of pMd that mention 'Called from:'.</summary>
function CfLines(const pMd: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pMd.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('Called from:') then
      Result:= Result + [L];
end;

/// <summary>pMd on one line (the runners' Flat), for failure details.</summary>
function Flat(const pMd: string): string;
begin
  Result:= 'md=' + pMd.Replace(#13#10, ' / ').Replace(#10, ' / ');
end;

procedure TDLT4fs3LspHoverCalledFromGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-hcf');
  try
    Fx.Put('src\uCf.pas', Src);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Td: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Fx.P('src\uCf.pas'))) + '},"position":';
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [
      TT4fLspReq.Req('textDocument/hover', Td + PosOf('^procedure TWorker\.Target;', 'Target') + '}'),
      TT4fLspReq.Req('textDocument/hover', Td + PosOf('^procedure TWorker\.DocTarget;', 'DocTarget') + '}'),
      TT4fLspReq.Req('textDocument/hover', Td + PosOf('^procedure TWorker\.Lonely;', 'Lonely') + '}'),
      TT4fLspReq.Req('textDocument/hover', Td + PosOf('^procedure TWorker\.Applied;', 'Applied') + '}'),
      TT4fLspReq.Req('draglint/hoverBundle', Td + PosOf('^procedure TWorker\.Target;', 'Target') + '}')]);
    try
      var MdT: string:= HoverMd(R, 11);  // dl:ok magic-literal@d0f3 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      var MdD: string:= HoverMd(R, 12);  // dl:ok magic-literal@4ca1 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      var MdL: string:= HoverMd(R, 13);  // dl:ok magic-literal@5ba2 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      var MdA: string:= HoverMd(R, 14);  // dl:ok magic-literal@3f9c -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('L0 every hover answered (non-empty markdown)', (MdT <> '') and (MdD <> '') and (MdL <> '') and (MdA <> ''));
      var CT: TArray<string>:= CfLines(MdT);
      FRec.Add('L1 Target (no-doc path): one Called from: line naming CallerA and CallerB', (Length(CT) = 1) and CT[0].Contains('CallerA') and CT[0].Contains('CallerB'), Flat(MdT));
      var CD: TArray<string>:= CfLines(MdD);
      FRec.Add('L2 DocTarget (doc path): one Called from: line naming CallerA and CallerB', (Length(CD) = 1) and CD[0].Contains('CallerA') and CD[0].Contains('CallerB'), Flat(MdD));
      FRec.Add('L2 control: the doc path really is the doc path (summary shown)', MdD.Contains('documented routine with two callers'));
      FRec.Add('L3 Lonely (no callers): no Called from: line', Length(CfLines(MdL)) = 0, Flat(MdL));
      FRec.Add('L4 Applied (block already holds the line): exactly one Called from:', TRegEx.Matches(MdA, 'Called from:').Count = 1, Flat(MdA));
      var B: TJSONValue:= R.ResultOf(15);  // dl:ok magic-literal@27c7 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      var Model: TJSONValue:= (if B = nil then nil else B.FindValue('model'));
      FRec.Add('L5 hoverBundle answered with a model', Model <> nil, 'raw=' + (if B = nil then '' else B.ToString));
      var Facts: Integer:= 0;
      if Model <> nil then
        for var F: TJSONValue in TT4s3.Elems(Model.FindValue('facts')) do
          if F.Value.Contains('Called from:') then
            Inc(Facts);
      FRec.Add('L5 hoverBundle model facts carry NO Called from: (the popup has its resolvedCallers grid)', Facts = 0);
      FRec.Add('L5 hoverBundle resolvedCallers still lists both callers', Length(TT4s3.Elems(B.FindValue('resolvedCallers'))) >= 2);
    finally
      R.Free;
    end;
    var Cli: string:= TT3.Go(Fx, ['hover', '--qname', 'uCf.TWorker.Target', '--db', TT4fDb.Guard(Fx.Db), '--format', 'md']).StdOut;
    var CC: TArray<string>:= CfLines(Cli);
    FRec.Add('C1 CLI hover --format md Target: one Called from: naming CallerA and CallerB', (Length(CC) = 1) and CC[0].Contains('CallerA') and CC[0].Contains('CallerB'), Flat(Cli));
    var CliL: string:= TT3.Go(Fx, ['hover', '--qname', 'uCf.TWorker.Lonely', '--db', TT4fDb.Guard(Fx.Db), '--format', 'md']).StdOut;
    FRec.Add('C2 CLI hover Lonely: answered, no Called from:', CliL.Contains('Lonely') and (Length(CfLines(CliL)) = 0), Flat(CliL));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspHoverCalledFromGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspHoverCalledFromGuardTest.T1LspHoverCalledFromCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspHoverCalledFromCheck', ['fixture indexed', 'L0 every hover answered (non-empty markdown)',
    'L1 Target (no-doc path): one Called from: line naming CallerA and CallerB', 'L2 DocTarget (doc path): one Called from: line naming CallerA and CallerB',
    'L2 control: the doc path really is the doc path (summary shown)', 'L3 Lonely (no callers): no Called from: line',
    'L4 Applied (block already holds the line): exactly one Called from:', 'L5 hoverBundle answered with a model',
    'L5 hoverBundle model facts carry NO Called from: (the popup has its resolvedCallers grid)', 'L5 hoverBundle resolvedCallers still lists both callers',
    'C1 CLI hover --format md Target: one Called from: naming CallerA and CallerB', 'C2 CLI hover Lonely: answered, no Called from:']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspHoverCalledFromGuardTest);

end.
