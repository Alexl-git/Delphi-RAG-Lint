unit DLT.V300r8.OwnFirst;

/// <summary>2.10 R8: `lsp --full-rules` shows the findings of the server's own pass while the full check works, then the full set.</summary>
/// <remarks>Category v300r8.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What one save publishes.</summary>
  [TestFixture]
  [Category('v300r8')]
  TDLTV300r8OwnFirstTest = class
  strict private
    FSaid: string; { what the last server wrote to stderr }
    function FramesOf(const pFlags: TArray<string>): TArray<string>;
  public
    /// <summary>Two publishes: the first without the findings only the full check knows, the last with them.</summary>
    [Test] procedure FullRules_OwnFindingsFirst;
    /// <summary>Without --full-rules a save publishes once.</summary>
    [Test] procedure Plain_PublishesOnce;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  OWN_RULE  = 'comparison-same-operands';   { a query rule: the server runs it itself }
  FULL_RULE = 'code-after-exit';  { only the full check knows it }
  SOURCE    = 'unit uShown;'#13#10'interface'#13#10'procedure Go(const AText: string);'#13#10'implementation'#13#10'procedure Go(const AText: string);'#13#10 +
    'begin'#13#10'  if AText = AText then Writeln(AText);'#13#10'  Exit;'#13#10'  Writeln(AText);'#13#10'end;'#13#10'end.'#13#10;

function TDLTV300r8OwnFirstTest.FramesOf(const pFlags: TArray<string>): TArray<string>;
const
  SHUTDOWN = 9;
  FALLBACK = 'full-rules fallback'; { the child stood still for its whole budget: a machine under full load }
  TRIES    = 3;
begin
  Result:= nil;
  var Fx: TC4Fx:= TC4Fx.Create('v300r8own');
  try
    Fx.Put('uShown.pas', SOURCE);
    var Args: TArray<string>:= ['lsp'];
    Args:= Args + pFlags;
    var Messages: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Fx.P('uShown.pas'))) + '}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(SHUTDOWN, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
    for var Attempt: Integer:= 1 to TRIES do
    begin
      Result:= nil;
      var Run: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, Args, Messages, Fx.Work, True);
      try
        var Parts: TArray<string>:= Run.Proc.StdOut.Split(['textDocument/publishDiagnostics']);
        FSaid:= Run.Proc.StdErr;
        for var I: Integer:= 1 to High(Parts) do Result:= Result + [Parts[I]];
      finally
        Run.Free;
      end;
      if not FSaid.Contains(FALLBACK) then Break;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV300r8OwnFirstTest.FullRules_OwnFindingsFirst;
begin
  var Shown: TArray<string>:= FramesOf(['--full-rules']);
  Assert.AreEqual<Integer>(2, Length(Shown), string.Join(#10, Shown) + FSaid);
  Assert.Contains(Shown[0], OWN_RULE);
  Assert.DoesNotContain(Shown[0], FULL_RULE);
  Assert.Contains(Shown[1], OWN_RULE);
  Assert.Contains(Shown[1], FULL_RULE);
end;

procedure TDLTV300r8OwnFirstTest.Plain_PublishesOnce;
begin
  var Shown: TArray<string>:= FramesOf(nil);
  Assert.AreEqual<Integer>(1, Length(Shown), string.Join(#10, Shown));
  Assert.Contains(Shown[0], OWN_RULE);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300r8OwnFirstTest);

end.
