unit DLT.V314small.McpCompile;

/// <summary>2.14 INT34. The MCP tool run_compile_check answers with the compiler messages whether or not it can store them.
/// It stores them only in the index that the call names with `db`; the served index stays as it is.</summary>
/// <remarks>RED on 2.13: each call on an indexed file ended with "attempt to write a readonly database". Starts dcc64.
/// Category v314small.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Calls of run_compile_check without an index, with a good one, a missing one and a write-protected one.</summary>
  [TestFixture]
  [Category('v314small')]
  TDLTV314smallMcpCompileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes a program that does not compile and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V314smallMcpCompileCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common;

const
  TEXT_PROGRAM = 'program Broken;'#13#10#13#10'uses'#13#10'  uFaulty in ''uFaulty.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10;
  TEXT_UNIT = 'unit uFaulty;'#13#10#13#10'interface'#13#10#13#10'procedure Go;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Go;'#13#10'begin'#13#10'  NobodyDeclaredThis;'#13#10'end;'#13#10#13#10'end.'#13#10;
  MESSAGE_CODE = 'E2003';
  FAILED = '"isError":true';
  COMPILE_TIMEOUT_MS = 600000;

procedure TDLTV314smallMcpCompileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v314mcpcompile');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    Fx.Put('src\Broken.dpr', TEXT_PROGRAM);
    Fx.Put('src\uFaulty.pas', TEXT_UNIT);
    var Served: string:= Fx.P('served.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Served, '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, R.Out);
    var Other: string:= Fx.P('other.sqlite');
    var Closed: string:= Fx.P('closed.sqlite');
    TFile.Copy(Served, Other);
    TFile.Copy(Served, Closed);
    TFile.SetAttributes(Closed, [TFileAttribute.faReadOnly]);
    { one call of the tool in a server that serves Served; the quotes of the JSON inside the answer are laid open }
    var Ask: TFunc<string, string>:= function(pDb: string): string
      begin
        var Member: string:= if pDb = '' then '' else ',"db":"' + pDb.Replace('\', '\\') + '"';
        Fx.Put('call.jsonl', '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'#10 +
          '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"run_compile_check","arguments":{"target":"' +
          Fx.P('src\Broken.dpr').Replace('\', '\\') + '"' + Member + '}}}'#10);
        Result:= TDLProcess.RunStdIn(TT3.Exe, ['serve', '--db', Served], Fx.P('call.jsonl'), Fx.Work, COMPILE_TIMEOUT_MS).StdOut.Replace('\"', '"');
      end;
    var Hints: TFunc<string, string>:= function(pDb: string): string
      begin
        Result:= Fx.Run(['query', 'hints', '--db', pDb]).Out;
      end;

    var Answer: string:= Ask('');
    FRec.Add('no_db_answers', Answer.Contains(MESSAGE_CODE) and not Answer.Contains(FAILED), Answer);
    FRec.Add('no_db_says_nothing_of_storing', Answer.Contains(MESSAGE_CODE) and not Answer.Contains('"stored"'), Answer);
    FRec.Add('keep_served_unchanged', not Hints(Served).Contains(MESSAGE_CODE), Hints(Served));

    Answer:= Ask(Other);
    FRec.Add('db_answers', Answer.Contains(MESSAGE_CODE) and Answer.Contains('"stored":true') and not Answer.Contains(FAILED), Answer);
    FRec.Add('db_holds_the_message', Hints(Other).Contains(MESSAGE_CODE) and Hints(Other).Contains('uFaulty.pas'), Hints(Other));

    Answer:= Ask(Served);
    FRec.Add('served_db_named', Answer.Contains('"stored":true') and Hints(Served).Contains(MESSAGE_CODE), Answer + Hints(Served));

    Answer:= Ask(Fx.P('missing.sqlite'));
    FRec.Add('missing_db_says_so', Answer.Contains(MESSAGE_CODE) and Answer.Contains('"stored":false') and Answer.Contains('database not found'), Answer);
    FRec.Add('keep_missing_not_made', not TFile.Exists(Fx.P('missing.sqlite')));

    Answer:= Ask(Closed);
    FRec.Add('closed_db_says_so', Answer.Contains(MESSAGE_CODE) and Answer.Contains('"stored":false') and not Answer.Contains(FAILED), Answer);
    TFile.SetAttributes(Closed, [TFileAttribute.faNormal]);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV314smallMcpCompileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV314smallMcpCompileTest.V314smallMcpCompileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V314smallMcpCompileCheck', ['keep_index', 'no_db_answers', 'no_db_says_nothing_of_storing', 'keep_served_unchanged', 'db_answers',
    'db_holds_the_message', 'served_db_named', 'missing_db_says_so', 'keep_missing_not_made', 'closed_db_says_so']);
  TDUnitX.RegisterTestFixture(TDLTV314smallMcpCompileTest);

end.
