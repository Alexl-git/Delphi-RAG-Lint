unit DLT.V230uireach23.Threads;

/// <summary>ui-call-reachable-in-console-or-service, 2.3 UIREACH23 (RULEMEAS23 FP-20): a constructor call of one
/// TThread-like class must not reach the Execute override of an unrelated sibling class.</summary>
/// <remarks>
/// Fixture tests\fixtures\v230-uireach23\svc: TWorkThread.Create runs ThreadProc, which calls the virtual Execute;
/// TUiThread.Execute shows a dialog, TQuietThread.Execute does not. A service constructs TQuietThread, TQuietChild
/// (whose constructor only calls inherited Create), TUiThread and TUiChild. Lines marked "// REACH" must be reported,
/// lines marked "// QUIET" must not. Before 2.3 the walk followed TWorkThread.Execute => TUiThread.Execute from every
/// TWorkThread.Create call and reported the two QUIET sites as well. 5 checks, all runs happen once in the set-up.
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Checks of the constructor-class constraint on the ui-call reachability walk.</summary>
  [TestFixture]
  [Category('v230uireach23')]
  TDLTV230UiReachThreadsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure UiReachThreadsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2i1.Common;

const
  HostRule  = 'ui-call-in-console-or-service';
  ReachRule = 'ui-call-reachable-in-console-or-service';
  FixRel    = 'tests\fixtures\v230-uireach23';
  WantReach = 2;  // USvc StartUi, StartUiChild
  WantQuiet = 2;  // USvc StartQuiet, StartQuietChild

{ "file:line rule" texts of the fixture lines carrying pMark. }
function MarkedSites(const pDir, pMark: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pDir, '*.pas') do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(F, TEncoding.ASCII);
    for var N: Integer:= 0 to High(Lines) do
      if Lines[N].Contains('// ' + pMark + ' ') then
        Result:= Result + [TPath.GetFileName(F) + ':' + IntToStr(N + 1) + ' ' + ReachRule];
  end;
end;

{ Message of the first finding of ReachRule at pFile:pLine in a lint --json output; '' when there is none. }
function MsgAt(const pOut, pFile: string; pLine: Integer): string;
begin
  Result:= '';
  var B: Integer:= pOut.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if SameText(C4Str(V, 'rule'), ReachRule) and SameText(TPath.GetFileName(C4Str(V, 'file_path')), pFile) and
          (C4Int(V, 'start_line') = pLine) then
          Exit(C4Str(V, 'message'));
  finally
    J.Free;
  end;
end;

procedure TDLTV230UiReachThreadsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230uireach23');
  try
    Fx.CopyFixture(FixRel);
    var Db: string:= Fx.P('svc.sqlite');
    Fx.Index(Fx.P('svc'), Db);
    FRec.Add('s:db', TFile.Exists(Db), 'no index for the svc fixture');
    var Reach: TArray<string>:= MarkedSites(Fx.P('svc'), 'REACH');
    var Quiet: TArray<string>:= MarkedSites(Fx.P('svc'), 'QUIET');
    FRec.Add('s:marks', (Length(Reach) = WantReach) and (Length(Quiet) = WantQuiet),
      Format('fixture markers: reach %d quiet %d (want %d/%d)', [Length(Reach), Length(Quiet), WantReach, WantQuiet]));
    var OnOut: string:= TT2i.Eng(Fx, ['lint-all', '--db', Db, '--rule', ReachRule, '--disable', HostRule, '--json']).StdOut;
    var Got: TArray<string>:= TT2i.OfRule(TT2i.FoundOf(OnOut), ReachRule);
    // the defect: a TWorkThread.Create call of a quiet class reached TUiThread.Execute
    var Extra: TArray<string>:= nil;
    for var Q: string in Quiet do
      if TT2i.Has(Got, Q) then
        Extra:= Extra + [Q];
    FRec.Add('s:quiet', Length(Extra) = 0, 'constructor calls of classes that show no dialog reported: ' + TT2i.Join(Extra));
    // positive control: a service that DOES construct the dialog-showing thread (or a descendant) still reports
    FRec.Add('s:ui', Length(TT2i.Minus(Reach, Got)) = 0, 'constructor calls of the dialog-showing thread missing: ' +
      TT2i.Join(TT2i.Minus(Reach, Got)) + ' (got ' + TT2i.Join(Got) + ')');
    var Svc: string:= Fx.P('svc\USvc.pas');
    var Line: Integer:= 0;
    var Lines: TArray<string>:= TFile.ReadAllLines(Svc, TEncoding.ASCII);
    for var N: Integer:= 0 to High(Lines) do
      if Lines[N].Contains('TUiThread.Create') then
        Line:= N + 1;
    var Msg: string:= MsgAt(OnOut, 'USvc.pas', Line);
    FRec.Add('s:msg', Msg.Contains('TUiThread.Execute') and Msg.Contains('dispatch'), 'message: ' + Msg);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230UiReachThreadsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230UiReachThreadsTest.UiReachThreadsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('UiReachThreadsCheck', ['s:db', 's:marks', 's:quiet', 's:ui', 's:msg']);
  TDUnitX.RegisterTestFixture(TDLTV230UiReachThreadsTest);

end.
