unit DLT.T4fs3.LspIfSourceconstGuard;

/// <summary>Twin of run_lsp_if_sourceconst_guard.ps1: the LSP didOpen lint evaluates `{$IF Ver &gt;= 2}` conditions that name SOURCE-DECLARED constants (untyped const Ver = 3 in a used project unit), exactly as `lint` does: garbage in the inactive {$ELSE} branch publishes no parser-error, garbage in the active branch still does (positive control), and both agree with `lint --json`.</summary>
/// <remarks>Same 5 checks as the runner (1:1; the runner's loop over the two fixtures is unrolled). Two scripted LSP sessions (didOpen, shutdown, exit; stdin from a file, spawned private engine) and spawned `lint --json` calls, each fixture indexed into its own scratch DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_if_sourceconst_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspIfSourceconstGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both fixtures once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspIfSourceconstCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Good = '  Result := 1;';
  Garbage = '  Result := := ) ;';
  Consts = 'unit uConsts;'#10'interface'#10'const'#10'  Ver = 3;'#10'implementation'#10'end.'#10;

/// <summary>The uIfc unit: {$IF Ver >= 2} pIf {$ELSE} pElse {$ENDIF}.</summary>
function IfcSrc(const pIf, pElse: string): string;
begin
  Result:= 'unit uIfc;'#10#10'interface'#10#10'function Pick: Integer;'#10#10'implementation'#10#10'uses uConsts;'#10#10'function Pick: Integer;'#10'begin'#10 +
    '{$IF Ver >= 2}'#10 + pIf + #10'{$ELSE}'#10 + pElse + #10'{$ENDIF}'#10'end;'#10#10'end.'#10;
end;

/// <summary>Writes one fixture folder (uIfc.pas, uConsts.pas) and indexes it into fx.sqlite there.</summary>
procedure NewFixture(pFx: TC4Fx; const pName, pIf, pElse: string);
begin
  pFx.Put(pName + '\uIfc.pas', IfcSrc(pIf, pElse));
  pFx.Put(pName + '\uConsts.pas', Consts);
  TT4s1.Idx(pFx, pFx.P(pName), pFx.P(pName + '\fx.sqlite'));
end;

/// <summary>Lines (1-based) of the LAST publishDiagnostics for the file, for the rule parser-error; 'NO-PUBLISH' when none was published.</summary>
function LspLines(pFx: TC4Fx; const pName: string): string;
begin
  var Pas: string:= pFx.P(pName + '\uIfc.pas');
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Pas)) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(TFile.ReadAllText(Pas, TEncoding.ASCII)) + '}}')) + TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));  // dl:ok large-magic-number@07e1 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
  var R: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp', '--db', TT4fDb.Guard(pFx.P(pName + '\fx.sqlite'))], Stdin, pFx.P(pName), True);
  try
    var Pubs: TArray<TJSONObject>:= R.Notifications('textDocument/publishDiagnostics');
    if Length(Pubs) = 0 then
      Exit('NO-PUBLISH');
    Result:= '';
    for var D: TJSONValue in TT4s1.Arr(Pubs[High(Pubs)], 'params.diagnostics') do
      if TT4s1.Str(D, 'code') = 'parser-error' then
        Result:= Result + (if Result = '' then '' else ',') + IntToStr(StrToIntDef(TT4s1.Str(D, 'range.start.line'), 0) + 1);
  finally
    R.Free;
  end;
end;

/// <summary>`lint --json` start_line values of the rule parser-error, joined by ','.</summary>
function CliLines(pFx: TC4Fx; const pName: string): string;
begin
  Result:= '';
  var Keep: TJSONValue;
  var Rows: TArray<TJSONValue>:= TT4s1.Rows(TT3.Go(pFx, ['lint', pFx.P(pName + '\uIfc.pas'), '--json', '--db', TT4fDb.Guard(pFx.P(pName + '\fx.sqlite'))]).StdOut, Keep);
  try
    for var V: TJSONValue in Rows do
      if TT4s1.Str(V, 'rule') = 'parser-error' then
        Result:= Result + (if Result = '' then '' else ',') + TT4s1.Str(V, 'start_line');
  finally
    Keep.Free;
  end;
end;

procedure TDLT4fs3LspIfSourceconstGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-ifc');
  try
    NewFixture(Fx, 'dead', Good, Garbage);
    NewFixture(Fx, 'live', Garbage, Good);
    var CliDead: string:= CliLines(Fx, 'dead');
    FRec.Add('lint reports no parser-error on the dead-branch fixture', CliDead = '', 'cli=[' + CliDead + ']');
    var LspDead: string:= LspLines(Fx, 'dead');
    var Det: string:= 'lsp=[' + LspDead + '] cli=[' + CliDead + ']';
    FRec.Add('dead-error (inactive ELSE) : parser-error count', LspDead = '', Det);
    FRec.Add('dead-error (inactive ELSE) : parity with lint --json', LspDead = CliDead, Det);
    var LspLive: string:= LspLines(Fx, 'live');
    var CliLive: string:= CliLines(Fx, 'live');
    Det:= 'lsp=[' + LspLive + '] cli=[' + CliLive + ']';
    FRec.Add('live-error (POSITIVE CONTROL) : parser-error count', (LspLive <> '') and (LspLive <> 'NO-PUBLISH'), Det);
    FRec.Add('live-error (POSITIVE CONTROL) : parity with lint --json', LspLive = CliLive, Det);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspIfSourceconstGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspIfSourceconstGuardTest.T1LspIfSourceconstCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspIfSourceconstCheck', ['lint reports no parser-error on the dead-branch fixture', 'dead-error (inactive ELSE) : parser-error count',
    'dead-error (inactive ELSE) : parity with lint --json', 'live-error (POSITIVE CONTROL) : parser-error count', 'live-error (POSITIVE CONTROL) : parity with lint --json']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspIfSourceconstGuardTest);

end.
