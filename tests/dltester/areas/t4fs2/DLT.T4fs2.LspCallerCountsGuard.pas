unit DLT.T4fs2.LspCallerCountsGuard;

/// <summary>Twin of run_lsp_caller_counts_guard.ps1: `draglint/callerCounts` answers a whole file's caller counts in ONE round trip. On a known
/// call graph (Thrice x3, Once x1, Never x0, plus a field and a property that must not appear) the counts are right (3 / 1 / 0), not constant,
/// routines only, the reply lines are 0-based (the interface declaration of Thrice), an unknown file answers an EMPTY list (not an error); a
/// routine whose callers are seen by TWO stores is counted once per distinct call site (3, not 6); and 16 routines come back in source order.</summary>
/// <remarks>One test per Check line of the runner (13). Every session is a scripted `lsp` run (initialize id 1, callerCounts id 2, shutdown id 3;
/// stdin from a file) on scratch DBs in a TC4Fx folder. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_caller_counts_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2LspCallerCountsGuardTest = class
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
    procedure T1LspCallerCountsGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  FIXTURE = '''
    unit uLens;
    interface
    type
      TThing = class
      private
        FCount: Integer;
      public
        procedure Thrice;
        procedure Once;
        procedure Never;
        property Count: Integer read FCount write FCount;
      end;
    procedure Driver;
    implementation
    procedure TThing.Thrice;
    begin
    end;
    procedure TThing.Once;
    begin
    end;
    procedure TThing.Never;
    begin
    end;
    procedure Driver;
    var
      T: TThing;
    begin
      T := TThing.Create;
      T.Thrice;
      T.Thrice;
      T.Thrice;
      T.Once;
    end;
    end.
    ''';
  ID_COUNTS = 2;
  ROUTINES = 16;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  ID_ANSWERED = 'the method answered';

type
  /// <summary>One line/count pair of a reply.</summary>
  TCount = record
    Line: Integer;
    Count: Integer;
  end;

/// <summary>The runner's CountsFor: nil result + Answered=False when the server did not answer (error or no result).</summary>
function CountsFor(pFx: TC4Fx; const pPath: string; const pDbs: array of string; out pAnswered: Boolean): TArray<TCount>;
begin
  Result:= nil;
  var Uri: string:= TT4fRpc.FileUri(pPath);
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_COUNTS, 'draglint/callerCounts', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(3, 'shutdown', '{}'));
  var A: TArray<string>:= ['lsp'];
  for var D: string in pDbs do
    A:= A + ['--db', TT4fDb.Guard(D)];
  var R: TT4fRpcResult:= TT4fRpc.Script(TS2.Exe, A, Stdin, pFx.Work, True);
  try
    var V: TJSONValue:= R.ResultOf(ID_COUNTS);
    pAnswered:= V is TJSONObject;
    if pAnswered then
    begin
      var Arr: TJSONValue:= TJSONObject(V).GetValue('counts');
      if Arr is TJSONArray then
        for var E: TJSONValue in TJSONArray(Arr) do
        begin
          var C: TCount;
          C.Line:= E.GetValue<Integer>('line', -1);
          C.Count:= E.GetValue<Integer>('count', -1);
          Result:= Result + [C];
        end;
    end;
  finally
    R.Free;
  end;
end;

function Find(const pCounts: TArray<TCount>; pLine: Integer; out pCount: Integer): Integer;
begin
  Result:= 0;
  pCount:= -1;
  for var C: TCount in pCounts do
    if C.Line = pLine then
    begin
      Inc(Result);
      pCount:= C.Count;
    end;
end;

function LineMatching(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TS2.Rx(pLines[I], pPattern) then
      Exit(I);
end;

procedure TDLT4fs2LspCallerCountsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2cc');
  try
    Fx.Put('src\uLens.pas', FIXTURE);
    var File1: string:= Fx.P('src\uLens.pas');
    var Db: string:= Fx.P('lens.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add('fixture indexed', FileExists(Db));
    var Answered: Boolean;
    var Counts: TArray<TCount>:= CountsFor(Fx, File1, [Db], Answered);
    FRec.Add(ID_ANSWERED, Answered, '<no result>');
    if not Answered then
      Exit;
    var Lines: TArray<string>:= Fx.Text('src\uLens.pas').Replace(#13#10, #10).Split([#10]);
    var CountOf: TFunc<string, Integer>:=
      function(pDecl: string): Integer
      begin
        Result:= -1;
        for var I: Integer:= 0 to High(Lines) do
          if TS2.Rx(Lines[I], pDecl) then
          begin
            var N: Integer;
            if Find(Counts, I, N) = 1 then
              Exit(N);
          end;
      end;
    FRec.Add('Thrice is reported with 3 callers', CountOf('^\s*procedure Thrice;') = 3, 'got=' + IntToStr(CountOf('^\s*procedure Thrice;')));  // dl:ok magic-literal@a03f -- REVIEWED 2026-12-08 DTEST4F: expected caller count copied from the runner check
    FRec.Add('Once is reported with 1 caller', CountOf('^\s*procedure Once;') = 1, 'got=' + IntToStr(CountOf('^\s*procedure Once;')));
    FRec.Add('Never is reported with 0 callers', CountOf('^\s*procedure Never;') = 0, 'got=' + IntToStr(CountOf('^\s*procedure Never;')));
    var Distinct: TList<Integer>:= TList<Integer>.Create;
    try
      for var C: TCount in Counts do
        if not Distinct.Contains(C.Count) then
          Distinct.Add(C.Count);
      FRec.Add('CONTROL: not every routine got the same count', Distinct.Count >= 2, 'distinct counts: ' + IntToStr(Distinct.Count));
    finally
      Distinct.Free;
    end;
    var FieldLine: Integer:= LineMatching(Lines, '^\s*FCount: Integer;');
    var PropLine: Integer:= LineMatching(Lines, '^\s*property Count: Integer read');
    var Dummy: Integer;
    FRec.Add('CONTROL: the private FIELD is not reported', Find(Counts, FieldLine, Dummy) = 0, 'line0=' + IntToStr(FieldLine));
    FRec.Add('CONTROL: the PROPERTY is not reported', Find(Counts, PropLine, Dummy) = 0, 'line0=' + IntToStr(PropLine));
    var ThriceDecl: Integer:= LineMatching(Lines, '^\s*procedure Thrice;');
    FRec.Add('CONTROL: lines are 0-BASED (interface decl of Thrice is reported)', Find(Counts, ThriceDecl, Dummy) > 0, '0-based decl line=' + IntToStr(ThriceDecl));
    var Unknown: TArray<TCount>:= CountsFor(Fx, Fx.P('src\uNotIndexed.pas'), [Db], Answered);
    FRec.Add('CONTROL: a file in no index answers an EMPTY list, not an error', Answered and (Length(Unknown) = 0), 'entries=' + IntToStr(Length(Unknown)));
    // ---- S1: a routine in TWO stores is counted once per distinct call site
    var Db2: string:= Fx.P('lens2.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db2);
    var Counts2: TArray<TCount>:= CountsFor(Fx, File1, [Db, Db2], Answered);
    var N2: Integer;
    var Hits2: Integer:= Find(Counts2, ThriceDecl, N2);
    FRec.Add('S1: Thrice across two stores holding the same callers is 3, not 6', (Hits2 = 1) and (N2 = 3), 'got=' + IntToStr(N2));  // dl:ok magic-literal@7188 -- REVIEWED 2026-12-08 DTEST4F: expected caller count copied from the runner check
    // ---- S2: lenses come in SOURCE order
    var Decl, Impl: string;
    Decl:= '';
    Impl:= '';
    for var I: Integer:= 1 to ROUTINES do
    begin
      Decl:= Decl + '    procedure R' + IntToStr(I) + ';'#10;
      Impl:= Impl + 'procedure TMany.R' + IntToStr(I) + ';'#10'begin'#10'end;'#10#10;
    end;
    Fx.Put('src\uMany.pas', 'unit uMany;'#10#10'interface'#10#10'type'#10'  TMany = class'#10'  public'#10 + Decl + '  end;'#10#10'implementation'#10#10 + Impl + 'end.'#10);
    TS2.Index(Fx, Fx.P('src'), Db);
    var CM: TArray<TCount>:= CountsFor(Fx, Fx.P('src\uMany.pas'), [Db], Answered);
    FRec.Add('S2: 16 routines reported', Length(CM) = ROUTINES, 'got=' + IntToStr(Length(CM)));
    var Ascending: Boolean:= True;
    for var I: Integer:= 1 to High(CM) do
      if CM[I].Line < CM[I - 1].Line then
        Ascending:= False;
    FRec.Add('S2: reply lines ascend (source order)', Ascending, 'lines=' + IntToStr(Length(CM)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2LspCallerCountsGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2LspCallerCountsGuardTest.T1LspCallerCountsGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspCallerCountsGuardCheck', [
    'fixture indexed', ID_ANSWERED, 'Thrice is reported with 3 callers', 'Once is reported with 1 caller', 'Never is reported with 0 callers',
    'CONTROL: not every routine got the same count', 'CONTROL: the private FIELD is not reported', 'CONTROL: the PROPERTY is not reported',
    'CONTROL: lines are 0-BASED (interface decl of Thrice is reported)', 'CONTROL: a file in no index answers an EMPTY list, not an error',
    'S1: Thrice across two stores holding the same callers is 3, not 6', 'S2: 16 routines reported', 'S2: reply lines ascend (source order)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2LspCallerCountsGuardTest);

end.
