unit DLT.T170n.V152FuscopeUsagesScope;

/// <summary>Twin of run_v152_FUSCOPE_usages_scope.ps1 (1.52 FUSCOPE): `usages --scope symbol|project|group|everywhere`. Three scratch projects (One: TAlpha / TBeta
/// with calls from uMain, Two: TGamma, Three: TDelta) each indexed into its own DB, a groupproj naming One + Two and a manifest (DRAGLINT_MANIFEST) naming the
/// three sections. P0/P1 the bare-name answer is unchanged and reports scope project; S1-S5 a position (or a qualified name) binds one symbol; R1 --scope project
/// widens to every Run of One; G1/G2 --scope group reads One + Two; E1 --scope everywhere reads all three; X1 an unknown scope word is a usage error; M1/M2 the
/// MCP find_usages tool answers the same scopes.</summary>
/// <remarks>All 14 checks of the runner, one test case each (the ids are the runner's messages). The process environment variable DRAGLINT_MANIFEST is set for
/// the run and cleared in the finally. Spawned engine; only a scratch folder is written. Category t170n.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FUSCOPE_usages_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t170n')]
  TDLT170nV152FuscopeUsagesScopeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152FuscopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>One `usages --json` answer: exit code, stdout, stderr and the parsed object (nil when stdout holds no JSON object).</summary>
  TAsk = record
    Code: Integer;
    Raw: string;
    Err: string;
    J: TJSONObject;
  end;

function ClassUnit(const pUnit, pCls: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#10'interface'#10'type'#10'  ' + pCls + ' = class'#10'  public'#10'    procedure Run;'#10'  end;'#10'implementation'#10 +
    'procedure ' + pCls + '.Run;'#10'begin'#10'end;'#10'end.'#10;
end;

function Esc(const pS: string): string;
begin
  Result:= pS.Replace('\', '\\');
end;

/// <summary>Runs `usages <pArgs> --json` and parses stdout from the first '{'; the caller frees J.</summary>
function Ask(pFx: TC4Fx; const pArgs: array of string): TAsk;
begin
  var A: TArray<string>:= ['usages'];
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--json'];
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, A, pFx.Work, 180000);  // dl:ok large-magic-number@c404, magic-literal@c404 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
  Result.Code:= R.ExitCode;
  Result.Raw:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.J:= nil;
  var B: Integer:= R.StdOut.IndexOf('{');
  if B >= 0 then
  begin
    var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
    if V is TJSONObject then
      Result.J:= TJSONObject(V)
    else
      V.Free;
  end;
end;

function DeclQ(const pA: TAsk): string;
begin
  Result:= '';
  if pA.J = nil then
    Exit;
  var L: TList<string>:= TList<string>.Create;
  try
    var D: TJSONArray:= pA.J.GetValue<TJSONArray>('declarations');
    if D <> nil then
      for var I: TJSONValue in D do
        L.Add(I.GetValue<string>('qname', ''));
    L.Sort(TIStringComparer.Ordinal);
    Result:= string.Join(',', L.ToArray);
  finally
    L.Free;
  end;
end;

function Calls(const pA: TAsk): Integer;
begin
  Result:= -1;
  if pA.J = nil then
    Exit;
  var C: TJSONArray:= pA.J.GetValue<TJSONArray>('calls');
  Result:= (if C = nil then 0 else C.Count);
end;

function ScopeOf(const pA: TAsk): string;
begin
  Result:= '';
  if pA.J <> nil then
    Result:= pA.J.GetValue<string>('scope', '');
end;

function IndexLine(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I] = pText then
      Exit(I + 1);
end;

/// <summary>The JSON-RPC replies of one `serve` run, keyed by id; each is freed by the caller.</summary>
function Serve(pFx: TC4Fx; const pDb, pTag: string; const pRequests: array of string): TObjectDictionary<string, TJSONValue>;
begin
  Result:= TObjectDictionary<string, TJSONValue>.Create([doOwnsValues]);
  var Lines: TArray<string>:= ['{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":' +
    '{"name":"t","version":"1"}}}'];
  for var S: string in pRequests do
    Lines:= Lines + [S];
  var InPath: string:= pFx.P(pTag + '.in.jsonl');
  TFile.WriteAllText(InPath, string.Join(#10, Lines) + #10, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.RunStdIn(TT3.Exe, ['serve', '--db', pDb], InPath, pFx.Work, 60000);  // dl:ok large-magic-number@81e2, magic-literal@81e2 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
  for var Ln: string in R.StdOut.Replace(#13#10, #10).Split([#10]) do
  begin
    var V: TJSONValue:= TJSONObject.ParseJSONValue(Ln);
    if V = nil then
      Continue;
    var Id: TJSONValue:= nil;
    if V is TJSONObject then
      Id:= TJSONObject(V).GetValue('id');
    if (Id <> nil) and (Id is not TJSONNull) then
      Result.AddOrSetValue(Id.Value, V)
    else
      V.Free;
  end;
end;

function ReplyText(pReplies: TObjectDictionary<string, TJSONValue>; const pId: string): string;
begin
  Result:= '';
  var V: TJSONValue;
  if pReplies.TryGetValue(pId, V) then
  begin
    var C: TJSONValue:= V.FindValue('result.content');
    if (C is TJSONArray) and (TJSONArray(C).Count > 0) then
      Result:= TJSONArray(C).Items[0].GetValue<string>('text', '');
  end;
end;

procedure TDLT170nV152FuscopeUsagesScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170nfuscope');
  try
    Fx.Put('one\uAlpha.pas', ClassUnit('uAlpha', 'TAlpha'));
    Fx.Put('one\uBeta.pas', ClassUnit('uBeta', 'TBeta'));
    var MainText: string:= 'unit uMain;'#10'interface'#10'uses uAlpha, uBeta;'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'var'#10'  A: TAlpha;'#10 +
      '  B: TBeta;'#10'begin'#10'  A := TAlpha.Create;'#10'  B := TBeta.Create;'#10'  A.Run;'#10'  B.Run;'#10'  B.Run;'#10'end;'#10'end.'#10;
    Fx.Put('one\uMain.pas', MainText);
    var UMain: string:= Fx.P('one\uMain.pas');
    var Ls: TArray<string>:= MainText.Split([#10]);
    var LineA: string:= IntToStr(IndexLine(Ls, '  A.Run;'));
    var LineB: string:= IntToStr(IndexLine(Ls, '  B.Run;'));
    const ColRun = '5';
    Fx.Put('one\AppOne.dpr', 'program AppOne;'#10'uses uAlpha in ''uAlpha.pas'', uBeta in ''uBeta.pas'', uMain in ''uMain.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('two\uGamma.pas', ClassUnit('uGamma', 'TGamma'));
    Fx.Put('two\AppTwo.dpr', 'program AppTwo;'#10'uses uGamma in ''uGamma.pas'';'#10'var G: TGamma;'#10'begin'#10'  G := TGamma.Create;'#10'  G.Run;'#10'end.'#10);
    Fx.Put('three\uDelta.pas', ClassUnit('uDelta', 'TDelta'));
    Fx.Put('three\AppThree.dpr', 'program AppThree;'#10'uses uDelta in ''uDelta.pas'';'#10'begin'#10'end.'#10);
    var DbOne: string:= Fx.P('one\_D-RAG\AppOne.sqlite');
    var DbTwo: string:= Fx.P('two\_D-RAG\AppTwo.sqlite');
    var DbThree: string:= Fx.P('three\_D-RAG\AppThree.sqlite');
    var POne: string:= Fx.P('one\AppOne.dpr');
    var PTwo: string:= Fx.P('two\AppTwo.dpr');
    var PThree: string:= Fx.P('three\AppThree.dpr');
    TT3.Go(Fx, ['index', '--project', POne, '--db', DbOne]);
    TT3.Go(Fx, ['index', '--project', PTwo, '--db', DbTwo]);
    TT3.Go(Fx, ['index', '--project', PThree, '--db', DbThree]);
    Fx.Put('grp\Both.groupproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <ItemGroup>'#10 +
      '    <Projects Include="..\one\AppOne.dproj">'#10'      <Dependencies/>'#10'    </Projects>'#10'    <Projects Include="..\two\AppTwo.dproj">'#10 +
      '      <Dependencies/>'#10'    </Projects>'#10'  </ItemGroup>'#10'</Project>'#10);
    Fx.Put('manifest\drag-lint.json', '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":"' + Esc(Fx.P('out')) + '","sections":[' +
      '{"name":"One","db":"' + Esc(DbOne) + '","include":["' + Esc(POne) + '"]},' +
      '{"name":"Two","db":"' + Esc(DbTwo) + '","include":["' + Esc(PTwo) + '"]},' +
      '{"name":"Three","db":"' + Esc(DbThree) + '","include":["' + Esc(PThree) + '"]}]}}');
    SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(Fx.P('manifest\drag-lint.json')));
    try
      var A: TAsk:= Ask(Fx, ['--name', 'Run', '--db', DbOne]);
      try
        FRec.Add('P0 bare --name Run answers both of One''s declarations (unchanged)', (A.Code = 0) and (DeclQ(A) = 'uAlpha.TAlpha.Run,uBeta.TBeta.Run') and
          (Calls(A) = 3), 'exit=' + IntToStr(A.Code) + ' decls=' + DeclQ(A) + ' calls=' + IntToStr(Calls(A)) + ' err=' + A.Err);  // dl:ok magic-literal@146c -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
        FRec.Add('P1 bare name with no position reports the scope it answered: project', ScopeOf(A) = 'project', 'scope=' + ScopeOf(A) + ' raw=' + A.Raw);
      finally
        A.J.Free;
      end;
      A:= Ask(Fx, ['--in', UMain, '--line', LineA, '--col', ColRun, '--db', DbOne]);
      try
        FRec.Add('S1 default at A.Run binds TAlpha.Run only', (A.Code = 0) and (DeclQ(A) = 'uAlpha.TAlpha.Run'), 'exit=' + IntToStr(A.Code) + ' decls=' + DeclQ(A));
        FRec.Add('S2 default at A.Run: one call, scope symbol', (Calls(A) = 1) and (ScopeOf(A) = 'symbol'), 'calls=' + IntToStr(Calls(A)) + ' scope=' + ScopeOf(A));
      finally
        A.J.Free;
      end;
      A:= Ask(Fx, ['--in', UMain, '--line', LineB, '--col', ColRun, '--db', DbOne, '--scope', 'symbol']);
      try
        FRec.Add('S3 --scope symbol at B.Run binds TBeta.Run with its two calls', (DeclQ(A) = 'uBeta.TBeta.Run') and (Calls(A) = 2),
          'decls=' + DeclQ(A) + ' calls=' + IntToStr(Calls(A)) + ' err=' + A.Err);
      finally
        A.J.Free;
      end;
      A:= Ask(Fx, ['--name', 'uAlpha.TAlpha.Run', '--db', DbOne]);
      try
        FRec.Add('S4 a qualified --name is bound: scope symbol, TAlpha.Run only', (DeclQ(A) = 'uAlpha.TAlpha.Run') and (ScopeOf(A) = 'symbol') and (Calls(A) = 1),
          'decls=' + DeclQ(A) + ' scope=' + ScopeOf(A) + ' calls=' + IntToStr(Calls(A)));
      finally
        A.J.Free;
      end;
      A:= Ask(Fx, ['--in', Fx.P('one\uAlpha.pas'), '--line', '9', '--col', '18', '--db', DbOne]);
      try
        FRec.Add('S5 on the implementation header of TAlpha.Run: bound to it, one call', (DeclQ(A) = 'uAlpha.TAlpha.Run') and (Calls(A) = 1) and
          (ScopeOf(A) = 'symbol'), 'decls=' + DeclQ(A) + ' calls=' + IntToStr(Calls(A)) + ' scope=' + ScopeOf(A) + ' err=' + A.Err);
      finally
        A.J.Free;
      end;
      A:= Ask(Fx, ['--in', UMain, '--line', LineA, '--col', ColRun, '--db', DbOne, '--scope', 'project']);
      try
        FRec.Add('R1 --scope project at A.Run: every Run of One (2 decls, 3 calls)', (DeclQ(A) = 'uAlpha.TAlpha.Run,uBeta.TBeta.Run') and (Calls(A) = 3) and  // dl:ok magic-literal@61de -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
          (ScopeOf(A) = 'project'), 'decls=' + DeclQ(A) + ' calls=' + IntToStr(Calls(A)) + ' scope=' + ScopeOf(A) + ' err=' + A.Err);
      finally
        A.J.Free;
      end;
      A:= Ask(Fx, ['--name', 'Run', '--db', DbOne, '--scope', 'group', '--group', Fx.P('grp\Both.groupproj')]);
      try
        FRec.Add('G1 --scope group: One + Two, not Three', (DeclQ(A) = 'uAlpha.TAlpha.Run,uBeta.TBeta.Run,uGamma.TGamma.Run') and (ScopeOf(A) = 'group'),
          'decls=' + DeclQ(A) + ' scope=' + ScopeOf(A) + ' err=' + A.Err);
        var Dbs: Integer:= 0;
        if (A.J <> nil) and (A.J.GetValue<TJSONArray>('databases') <> nil) then
          Dbs:= A.J.GetValue<TJSONArray>('databases').Count;
        FRec.Add('G2 --scope group lists the two databases it read', Dbs = 2, 'databases=' + IntToStr(Dbs));
      finally
        A.J.Free;
      end;
      A:= Ask(Fx, ['--name', 'Run', '--db', DbOne, '--scope', 'everywhere']);
      try
        FRec.Add('E1 --scope everywhere: One + Two + Three', (DeclQ(A) = 'uAlpha.TAlpha.Run,uBeta.TBeta.Run,uDelta.TDelta.Run,uGamma.TGamma.Run') and
          (ScopeOf(A) = 'everywhere'), 'decls=' + DeclQ(A) + ' scope=' + ScopeOf(A) + ' err=' + A.Err);
      finally
        A.J.Free;
      end;
      A:= Ask(Fx, ['--name', 'Run', '--db', DbOne, '--scope', 'galaxy']);
      try
        FRec.Add('X1 unknown scope: exit 2, names the four words', (A.Code = 2) and TRegEx.IsMatch(A.Raw + A.Err, 'symbol\|project\|group\|everywhere'),
          'exit=' + IntToStr(A.Code) + ' out=' + A.Raw + ' err=' + A.Err);
      finally
        A.J.Free;
      end;
      var Rep: TObjectDictionary<string, TJSONValue>:= Serve(Fx, DbOne, 'mcp', [
        '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"find_usages","arguments":{"file":"' + Esc(UMain) + '","line":' + LineA + ',"col":' +
          ColRun + '}}}',
        '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"find_usages","arguments":{"name":"Run","scope":"everywhere"}}}']);
      try
        var T1: string:= ReplyText(Rep, '1');
        var T2: string:= ReplyText(Rep, '2');
        FRec.Add('M1 MCP find_usages at A.Run: scope symbol bound to TAlpha.Run, one call row', TRegEx.IsMatch(T1, 'scope symbol \(uAlpha\.TAlpha\.Run\)') and
          (TRegEx.Matches(T1, '(?m)^calls ').Count = 1), 'text=' + T1);
        FRec.Add('M2 MCP find_usages scope everywhere: Delta (third project) is listed', TRegEx.IsMatch(T2, 'scope everywhere') and
          TRegEx.IsMatch(T2, 'uDelta\.TDelta\.Run'), 'text=' + T2);
      finally
        Rep.Free;
      end;
    finally
      SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170nV152FuscopeUsagesScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170nV152FuscopeUsagesScopeTest.T1V152FuscopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152FuscopeCheck', [
    'P0 bare --name Run answers both of One''s declarations (unchanged)',
    'P1 bare name with no position reports the scope it answered: project',
    'S1 default at A.Run binds TAlpha.Run only',
    'S2 default at A.Run: one call, scope symbol',
    'S3 --scope symbol at B.Run binds TBeta.Run with its two calls',
    'S4 a qualified --name is bound: scope symbol, TAlpha.Run only',
    'S5 on the implementation header of TAlpha.Run: bound to it, one call',
    'R1 --scope project at A.Run: every Run of One (2 decls, 3 calls)',
    'G1 --scope group: One + Two, not Three',
    'G2 --scope group lists the two databases it read',
    'E1 --scope everywhere: One + Two + Three',
    'X1 unknown scope: exit 2, names the four words',
    'M1 MCP find_usages at A.Run: scope symbol bound to TAlpha.Run, one call row',
    'M2 MCP find_usages scope everywhere: Delta (third project) is listed']);
  TDUnitX.RegisterTestFixture(TDLT170nV152FuscopeUsagesScopeTest);

end.
