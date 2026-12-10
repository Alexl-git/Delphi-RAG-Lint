unit DLT.T4fs7.V166TailsF;

/// <summary>Twin of run_v166_TAILS_F.ps1: N13: `query regions` survives a file another process holds open (exit 0 or 1, no crash, a WARNING names the file); N12: the MCP find_callers receiver_type answers from EVERY served database (2 callers, one per database; stderr names both databases).</summary>
/// <remarks>Same 8 checks as the runner (1:1). The lock is a TFileStream opened with fmShareExclusive in the test process (the runner's FileShare.None); one spawned `serve --db one --db two` session with its stdin read from a file. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_TAILS_F.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7V166TailsFTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V166TailsFCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

function UnitText(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'type'#10'  TGenFoo = class'#10'  public'#10'    procedure Assign(ASrc: TGenFoo);'#10'  end;'#10#10'procedure UseAll;'#10#10 +
    'implementation'#10#10'procedure TGenFoo.Assign(ASrc: TGenFoo);'#10'begin'#10'end;'#10#10'procedure UseAll;'#10'var'#10'  F, G: TGenFoo;'#10'begin'#10'  F.Assign(G);'#10'end;'#10#10'end.'#10;
end;

procedure TDLT4fs7V166TailsFTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-tailsf');
  try
    Fx.Put('fx\uLock.pas', 'unit uLock;'#10#10'interface'#10#10'procedure P;'#10#10'implementation'#10#10'{$REGION ''DB-RAD 1''}'#10'procedure P;'#10'begin'#10'end;'#10'{$ENDREGION}'#10#10'end.'#10);
    var Ix: Integer:= TT4s1.Idx(Fx, Fx.P('fx'), '');
    FRec.Add('fixture indexed', Ix = 0, 'exit=' + IntToStr(Ix));
    var Free: TDLProcResult:= TT3.Go(Fx, ['query', 'regions', '--file', 'uLock.pas', '--db', TT4fDb.Guard(Fx.Db), '--json']);
    FRec.Add('N13 control: 1 region while the file is free', (Free.ExitCode = 0) and Free.Both.Contains('DB-RAD 1'), 'exit ' + IntToStr(Free.ExitCode));
    var Lock: TFileStream:= TFileStream.Create(Fx.P('fx\uLock.pas'), fmOpenRead or fmShareExclusive);
    try
      Fx.Cwd:= Fx.P('fx');
      var Lk: TDLProcResult:= TT3.Go(Fx, ['query', 'regions', '--file', 'uLock.pas', '--db', TT4fDb.Guard(Fx.Db), '--json']);
      Fx.Cwd:= '';
      FRec.Add('N13 locked file: exit 0 or 1, not a crash', (Lk.ExitCode = 0) or (Lk.ExitCode = 1), 'got ' + IntToStr(Lk.ExitCode));
      FRec.Add('N13 locked file: a warning names the file', Lk.Both.Contains('uLock.pas') and TRegEx.IsMatch(Lk.Both, 'WARNING', [roIgnoreCase]), 'got: ' + Lk.Both.Replace(#13#10, ' | '));
    finally
      Lock.Free;
    end;
    var Dbs: TArray<string>:= nil;
    for var N: string in ['uMcpOne', 'uMcpTwo'] do
    begin
      Fx.Put(N + '\' + N + '.pas', UnitText(N));
      var Q: string:= Fx.P(N + '.sqlite');
      var Ex: Integer:= TT4s1.Idx(Fx, Fx.P(N), Q);
      FRec.Add(Format('N12 fixture %s indexed', [N]), Ex = 0, 'exit=' + IntToStr(Ex));
      Dbs:= Dbs + [Q];
    end;
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Dbs[0], [TT4s7.InitLineId(0),
      TT4s7.CallLine(1, 'find_callers', '{"name":"Assign","receiver_type":"TGen*"}')], ['--db', TT4fDb.Guard(Dbs[1])]);
    try
      FRec.Add('MCP serve ended within 60 s', not R.Proc.TimedOut, 'timed out');
      var Txt: string:= TT4s7.ToolText(R, 1);
      FRec.Add('N12 control: the server serves both databases', TRegEx.IsMatch(R.Proc.StdErr, 'serving 2 database', [roIgnoreCase]), 'stderr: ' + R.Proc.StdErr);
      FRec.Add('N12 receiver_type finds the site of EACH database (2 callers, one per database)', TRegEx.IsMatch(Txt, '2 caller\(s\) with receiver type matching "TGen\*"'), 'got: ' + Txt.Replace(#10, ' | '));
    finally
      R.Free;
    end;
    FRec.Add('no exception', True);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7V166TailsFTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7V166TailsFTest.T1V166TailsFCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V166TailsFCheck', ['fixture indexed',
    'N13 control: 1 region while the file is free',
    'N13 locked file: exit 0 or 1, not a crash',
    'N13 locked file: a warning names the file',
    'N12 control: the server serves both databases',
    'N12 receiver_type finds the site of EACH database (2 callers, one per database)',
    'N12 fixture uMcpOne indexed',
    'N12 fixture uMcpTwo indexed',
    'MCP serve ended within 60 s',
    'no exception']);
  TDUnitX.RegisterTestFixture(TDLT4fs7V166TailsFTest);

end.