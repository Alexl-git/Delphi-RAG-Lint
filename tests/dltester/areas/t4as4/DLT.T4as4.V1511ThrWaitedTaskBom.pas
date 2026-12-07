unit DLT.T4as4.V1511ThrWaitedTaskBom;

/// <summary>Twin of run_v1511_THR_waited_task_bom.ps1: exception-escapes-thread is quiet for waited tasks (Wait / WaitForAll / chained Wait) and fires on an un-waited assigned task, a bare TTask.Run and a task whose sibling was waited; --disable silences it; a BOM file with an invalid byte still gets anonymous-thread-not-started.</summary>
/// <remarks>Same 7 checks as the runner: fixture waited.pas copied from tests\autotest\fixtures\v1511-THR, plus one generated BOM + invalid-byte file; spawned `lint &lt;file&gt; --rule &lt;r&gt; --json` without an index. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_THR_waited_task_bom.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V1511ThrWaitedTaskBomTest = class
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
    procedure T4WaitedTaskCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T4as1.Common;

function LinesOf(pFx: TC4Fx; const pFile, pRule: string; const pExtra: array of string): TArray<Integer>;
begin
  var A: TArray<string>:= ['lint', pFile, '--rule', pRule];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= nil;
  for var F: TTwinFind in TT4.Finds(pFx, A) do
    Result:= Result + [F.Line];
end;

function Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pList do
    if L = pLine then
      Exit(True);
end;

procedure TDLT4as4V1511ThrWaitedTaskBomTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4thrbom');
  try
    TTwinKit.CopyOne(Fx, 'tests\autotest\fixtures\v1511-THR\waited.pas', 'fx');
    var W: string:= Fx.P('fx\waited.pas');
    var Got: TArray<Integer>:= LinesOf(Fx, W, 'exception-escapes-thread', []);
    var Early: Integer:= 0;
    for var L: Integer in Got do
      if L < 50 then  // dl:ok magic-literal@9b4c -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
        Inc(Early);
    FRec.Add('W1 waited / WaitForAll / chained-Wait lambdas are quiet', Early = 0, '');
    FRec.Add('P1 positive control: un-waited assigned task fires', Has(Got, 57), '');  // dl:ok large-magic-number@d427, magic-literal@d427 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('P2 positive control: bare TTask.Run fires', Has(Got, 67), '');  // dl:ok large-magic-number@c8cf, magic-literal@c8cf -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('P3 positive control: task A waited does not hide task T', Has(Got, 78), '');  // dl:ok large-magic-number@eb03, magic-literal@eb03 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('P4 exactly three findings', Length(Got) = 3, 'n=' + IntToStr(Length(Got)));  // dl:ok magic-literal@d267 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var Off: TArray<Integer>:= LinesOf(Fx, W, 'exception-escapes-thread', ['--disable', 'exception-escapes-thread']);
    FRec.Add('P5 --disable silences them', Length(Off) = 0, '');
    var Txt: string:= 'unit bomthr;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  System.Classes;'#13#10#13#10'// copyright XX'#13#10 +
      'procedure NotStarted;'#13#10'var'#13#10'  T: TThread;'#13#10'begin'#13#10'  T:= TThread.CreateAnonymousThread('#13#10'    procedure'#13#10'    begin'#13#10'    end);'#13#10'end;'#13#10#13#10'end.'#13#10;
    var Bytes: TBytes:= TEncoding.ASCII.GetBytes(Txt);
    var At: Integer:= Txt.IndexOf('XX');
    Bytes[At]:= $AE;  // dl:ok magic-literal@df09 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    Bytes[At + 1]:= $A9;  // dl:ok magic-literal@baa0 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var Bom: TBytes:= [$EF, $BB, $BF];  // dl:ok magic-literal@7cf1 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    TFile.WriteAllBytes(Fx.P('bomthr.pas'), Bom + Bytes);
    var B: TArray<Integer>:= LinesOf(Fx, Fx.P('bomthr.pas'), 'anonymous-thread-not-started', []);
    FRec.Add('B1 BOM + invalid byte file still gets anonymous-thread-not-started', Length(B) >= 1, 'n=' + IntToStr(Length(B)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V1511ThrWaitedTaskBomTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V1511ThrWaitedTaskBomTest.T4WaitedTaskCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4WaitedTaskCheck', ['W1 waited / WaitForAll / chained-Wait lambdas are quiet', 'P1 positive control: un-waited assigned task fires', 'P2 positive control: bare TTask.Run fires',
    'P3 positive control: task A waited does not hide task T', 'P4 exactly three findings', 'P5 --disable silences them', 'B1 BOM + invalid byte file still gets anonymous-thread-not-started']);
  TDUnitX.RegisterTestFixture(TDLT4as4V1511ThrWaitedTaskBomTest);

end.
