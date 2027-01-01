unit DLT.T170l.V152TailsEng2;

/// <summary>Twin of run_v152_TAILS-ENG2.ps1 (lane v152 TAILS-ENG2, three engine tails of 1.52): G the resolver types `var B:= M[K]` through the project's OWN
/// class default indexer (generic and plain) so B.Side binds to TBranch.Side (G1-G4) and a default that answers K stays unbound (G5, G6 negative controls);
/// P member-could-be-private treats a member referenced only inside an inactive {$IFDEF} block as used (P1) and still fires for OnlyHere / InComment (P2,
/// P3); S an UNINDEXED .groupproj peer that reaches a unit through its search path withholds the unused-global verdict (S1), its stderr names the peer (S2),
/// and without the search path the verdict fires with no peer line (S3).</summary>
/// <remarks>All 13 checks of the runner, one test case each (the ids are the runner's messages). Only a scratch folder is written; the fixtures are the
/// runner's own text plus tests\lint\xproj. Category t170l.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v152_TAILS-ENG2.ps1 twin.</summary>
  [TestFixture]
  [Category('t170l')]
  TDLT170lV152TailsEng2Test = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152TailsEng2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit,
  DLT.T2c4.Common;

const
  CSideReceivers = 6;
  COwn =
    'unit uOwn;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'type'#10 +
    '  TBranch = class'#10 +
    '  public'#10 +
    '    Side: string;'#10 +
    '  end;'#10 +
    ''#10 +
    '  TMyMap<K, V> = class'#10 +
    '  private'#10 +
    '    function GetItem(const AKey: K): V;'#10 +
    '  public'#10 +
    '    property Items[const AKey: K]: V read GetItem; default;'#10 +
    '  end;'#10 +
    ''#10 +
    '  TKeyMap<K, V> = class'#10 +
    '  private'#10 +
    '    function GetKey(const AValue: V): K;'#10 +
    '  public'#10 +
    '    property Keys[const AValue: V]: K read GetKey; default;'#10 +
    '  end;'#10 +
    ''#10 +
    '  TBranchList = class'#10 +
    '  private'#10 +
    '    function GetB(AIndex: Integer): TBranch;'#10 +
    '  public'#10 +
    '    property B[AIndex: Integer]: TBranch read GetB; default;'#10 +
    '  end;'#10 +
    ''#10 +
    'procedure Go(const M: TMyMap<string, TBranch>; const L: TBranchList; const R: TMyMap<TBranch, string>;'#10 +
    '  const Km: TKeyMap<string, TBranch>);'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'function TMyMap<K, V>.GetItem(const AKey: K): V;'#10 +
    'begin'#10 +
    '  Result:= Default(V);'#10 +
    'end;'#10 +
    ''#10 +
    'function TKeyMap<K, V>.GetKey(const AValue: V): K;'#10 +
    'begin'#10 +
    '  Result:= Default(K);'#10 +
    'end;'#10 +
    ''#10 +
    'function TBranchList.GetB(AIndex: Integer): TBranch;'#10 +
    'begin'#10 +
    '  Result:= nil;'#10 +
    'end;'#10 +
    ''#10 +
    'procedure Go(const M: TMyMap<string, TBranch>; const L: TBranchList; const R: TMyMap<TBranch, string>;'#10 +
    '  const Km: TKeyMap<string, TBranch>);'#10 +
    'begin'#10 +
    '  var B:= M[''x''];'#10 +
    '  B.Side:= ''g1'';'#10 +
    '  var Mp:= TMyMap<string, TBranch>.Create;'#10 +
    '  var D:= Mp[''z''];'#10 +
    '  D.Side:= ''g2'';'#10 +
    '  var C:= L[0];'#10 +
    '  C.Side:= ''g3'';'#10 +
    '  var W: TBranch:= M[''v''];'#10 +
    '  W.Side:= ''g4'';'#10 +
    '  var K:= R[nil];'#10 +
    '  K.Side:= ''g5'';'#10 +
    '  var Q:= Km[nil];'#10 +
    '  Q.Side:= ''g6'';'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CUMsg =
    'unit UMsg;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'type'#10 +
    '  TMsgTool = class'#10 +
    '  public'#10 +
    '    class function MsgToString(AMsg: Integer): string;'#10 +
    '    class function OnlyHere(AMsg: Integer): string;'#10 +
    '    class function InComment(AMsg: Integer): string;'#10 +
    '  end;'#10 +
    ''#10 +
    'procedure RunMsg;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'class function TMsgTool.MsgToString(AMsg: Integer): string;'#10 +
    'begin'#10 +
    '  Result:= IntToStr(AMsg);'#10 +
    'end;'#10 +
    ''#10 +
    'class function TMsgTool.OnlyHere(AMsg: Integer): string;'#10 +
    'begin'#10 +
    '  Result:= MsgToString(AMsg);'#10 +
    'end;'#10 +
    ''#10 +
    'class function TMsgTool.InComment(AMsg: Integer): string;'#10 +
    'begin'#10 +
    '  Result:= OnlyHere(AMsg);'#10 +
    'end;'#10 +
    ''#10 +
    'procedure RunMsg;'#10 +
    'begin'#10 +
    '  TMsgTool.InComment(1);'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CUCaller =
    'unit UCaller;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'procedure RunCaller;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'uses'#10 +
    '  UMsg;'#10 +
    ''#10 +
    '{ InComment is only named in this comment, outside any conditional block. }'#10 +
    ''#10 +
    'procedure RunCaller;'#10 +
    'begin'#10 +
    '  RunMsg;'#10 +
    '{$IFDEF TRACE_CODESITE}'#10 +
    '  Writeln(TMsgTool.MsgToString(42));'#10 +
    '{$ENDIF}'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CPDpr =
    'program PApp;'#10 +
    ''#10 +
    'uses'#10 +
    '  UMsg in ''UMsg.pas'','#10 +
    '  UCaller in ''UCaller.pas'';'#10 +
    ''#10 +
    'begin'#10 +
    '  RunCaller;'#10 +
    'end.'#10;
  CPDproj =
    '<?xml version="1.0" encoding="utf-8"?>'#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup><MainSource>PApp.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config><Base>true</Base></PropertyGroup>'#10 +
    '  <ItemGroup>'#10 +
    '    <DelphiCompile Include="PApp.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    '    <DCCReference Include="UMsg.pas"/>'#10 +
    '    <DCCReference Include="UCaller.pas"/>'#10 +
    '  </ItemGroup>'#10 +
    '</Project>'#10;

/// <summary>The bound target of a receiver text; empty when the receiver is unknown.</summary>
function BoundOf(const pBound: TDictionary<string, string>; const pRcv: string): string;
begin
  if not pBound.TryGetValue(pRcv, Result) then
    Result:= '';
end;

/// <summary>Number of findings of one rule whose message matches a pattern.</summary>
function Hits(const pAll: TArray<TTwinFind>; const pRule, pPattern: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and TRegEx.IsMatch(F.Msg, pPattern) then
      Inc(Result);
end;

/// <summary>Number of stderr lines that name the peer App2 and say it has no index.</summary>
function PeerLines(const pErr: string): Integer;
begin
  Result:= 0;
  for var L: string in pErr.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('App2') and L.Contains('no index') then
      Inc(Result);
end;

procedure TDLT170lV152TailsEng2Test.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1V152TailsEng2Check');
  var Fx: TC4Fx:= TC4Fx.Create('tailseng2');
  try
    { the names stand in the interface part (2.18) }
    Fx.Put('drag-lint-lint.json', '{"params":{"unused-global":{"sections":"all"}}}');
    // G: own class default indexer
    Fx.Put('g\uOwn.pas', COwn);
    var GDb: string:= Fx.P('g.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('g'), '--db', GDb]);
    var Rows: TTwinRows:= TTwinKit.Sql(Fx, GDb, 'SELECT r.receiver_text AS rcv, s.qualified_name AS target FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
      'WHERE r.name_text = ''Side'' AND r.receiver_text IS NOT NULL AND r.receiver_text <> ''''');
    var Bound: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var I: Integer:= 0 to Rows.Count - 1 do
      begin
        var Rcv: string:= Rows.Cell(I, 'rcv');
        var Tg: string:= Rows.Cell(I, 'target');
        if Tg <> '' then
          Bound.AddOrSetValue(Rcv, Tg)
        else if not Bound.ContainsKey(Rcv) then
          Bound.Add(Rcv, '');
      end;
      FRec.Add('G0 sanity: six Side receivers read back', Bound.Count = CSideReceivers, 'got=' + IntToStr(Bound.Count));
      FRec.Add('G1 var B:= M[K] (TMyMap<string, TBranch> parameter) -> B.Side binds', BoundOf(Bound, 'B') = 'uOwn.TBranch.Side', 'got=''' + BoundOf(Bound, 'B') + '''');
      FRec.Add('G2 var D:= Mp[K] (Mp an inline TMyMap<string, TBranch>) -> D.Side binds', BoundOf(Bound, 'D') = 'uOwn.TBranch.Side', 'got=''' + BoundOf(Bound, 'D') + '''');
      FRec.Add('G3 var C:= L[0] (TBranchList, non-generic own default) -> C.Side binds', BoundOf(Bound, 'C') = 'uOwn.TBranch.Side', 'got=''' + BoundOf(Bound, 'C') + '''');
      FRec.Add('G4 control: written type var W: TBranch:= M[K] binds', BoundOf(Bound, 'W') = 'uOwn.TBranch.Side', 'got=''' + BoundOf(Bound, 'W') + '''');
      FRec.Add('G5 negative: TMyMap<TBranch, string>[K] is a string -- K.Side unbound', BoundOf(Bound, 'K') <> 'uOwn.TBranch.Side', 'got=''' + BoundOf(Bound, 'K') + '''');
      FRec.Add('G6 negative: TKeyMap<string, TBranch> default answers K = string -- Q.Side unbound', BoundOf(Bound, 'Q') <> 'uOwn.TBranch.Side', 'got=''' + BoundOf(Bound, 'Q') + '''');
    finally
      Bound.Free;
    end;

    // P: member-could-be-private, inactive {$IFDEF} caller
    Fx.Put('p\UMsg.pas', CUMsg);
    Fx.Put('p\UCaller.pas', CUCaller);
    Fx.Put('p\PApp.dpr', CPDpr);
    Fx.Put('p\PApp.dproj', CPDproj);
    var PProj: string:= Fx.P('p\PApp.dproj');
    var PDb: string:= Fx.P('p\_D-RAG\PApp.sqlite');
    TDirectory.CreateDirectory(ExtractFilePath(PDb));
    var Ix: TDLRunResult:= TTwinKit.Eng(Fx, ['index', '--project', PProj, '--db', PDb]);
    if Ix.ExitCode <> 0 then
      raise EInvalidOpException.Create('index PApp failed: ' + Ix.StdOut);
    var Pr: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', PDb, '--project', PProj, '--json', '--no-stand-down', '--rule', 'member-could-be-private']);
    var Pf: TArray<TTwinFind>:= TTwinKit.FindsOf(Pr.StdOut);
    var N1: Integer:= Hits(Pf, 'member-could-be-private', '\.MsgToString\b');
    var N2: Integer:= Hits(Pf, 'member-could-be-private', '\.OnlyHere\b');
    var N3: Integer:= Hits(Pf, 'member-could-be-private', '\.InComment\b');
    FRec.Add('P1 MsgToString called only under an inactive {$IFDEF} in UCaller -> silent', N1 = 0, 'hits=' + IntToStr(N1));
    FRec.Add('P2 control: OnlyHere (own unit only) fires', N2 = 1, 'hits=' + IntToStr(N2));
    FRec.Add('P3 control: InComment (other unit names it only in a plain comment) fires', N3 = 1, 'hits=' + IntToStr(N3));

    // S: unindexed peer reaching a unit via its search path
    Fx.CopyFixture('tests\lint\xproj', 'x');
    var P1: string:= Fx.P('x\App1\App1.dproj');
    var Real1: string:= Fx.P('x\App1\_D-RAG\App1.sqlite');
    TDirectory.CreateDirectory(ExtractFilePath(Real1));
    Ix:= TTwinKit.Eng(Fx, ['index', '--project', P1, '--db', Real1]);
    if Ix.ExitCode <> 0 then
      raise EInvalidOpException.Create('index App1 failed: ' + Ix.StdOut);
    var D2: string:= Fx.P('x\App2\App2.dproj');
    var P2: string:= Fx.P('x\App2\App2.dpr');
    var Sd: string:= TRegEx.Replace(TFile.ReadAllText(D2, TEncoding.ASCII), '(?m)^\s*<DCCReference Include="\.\.\\App1\\UShared\.pas"/>\r?\n', '');
    var Sp: string:= TFile.ReadAllText(P2, TEncoding.ASCII).Replace('UShared in ''..\App1\UShared.pas'',', 'UShared,');
    var WithPath: string:= Sd.Replace('<Base>true</Base></PropertyGroup>',
      '<Base>true</Base></PropertyGroup><PropertyGroup><DCC_UnitSearchPath>..\App1;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>');
    TFile.WriteAllText(D2, WithPath, TEncoding.ASCII);
    TFile.WriteAllText(P2, Sp, TEncoding.ASCII);
    var S1: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', Real1, '--project', P1, '--json', '--no-stand-down', '--rule', 'unused-global']);
    var U1: Integer:= Hits(TTwinKit.FindsOf(S1.StdOut), 'unused-global', '\bUsedOnlyByApp2\b');
    FRec.Add('S1 App2 reaches UShared via DCC_UnitSearchPath only -> UsedOnlyByApp2 withheld', U1 = 0, 'hits=' + IntToStr(U1));
    FRec.Add('S2 stderr names the unindexed peer App2', PeerLines(S1.StdErr) = 1, 'lines=' + IntToStr(PeerLines(S1.StdErr)));
    TFile.WriteAllText(D2, Sd, TEncoding.ASCII);
    var S3: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', Real1, '--project', P1, '--json', '--no-stand-down', '--rule', 'unused-global']);
    var U3: Integer:= Hits(TTwinKit.FindsOf(S3.StdOut), 'unused-global', '\bUsedOnlyByApp2\b');
    FRec.Add('S3 control: no search path to App1 -> UsedOnlyByApp2 fires, no peer line', (U3 = 1) and (PeerLines(S3.StdErr) = 0),
      'hits=' + IntToStr(U3) + ' lines=' + IntToStr(PeerLines(S3.StdErr)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT170lV152TailsEng2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170lV152TailsEng2Test.T1V152TailsEng2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152TailsEng2Check', ['G0 sanity: six Side receivers read back', 'G1 var B:= M[K] (TMyMap<string, TBranch> parameter) -> B.Side binds',
    'G2 var D:= Mp[K] (Mp an inline TMyMap<string, TBranch>) -> D.Side binds', 'G3 var C:= L[0] (TBranchList, non-generic own default) -> C.Side binds',
    'G4 control: written type var W: TBranch:= M[K] binds', 'G5 negative: TMyMap<TBranch, string>[K] is a string -- K.Side unbound',
    'G6 negative: TKeyMap<string, TBranch> default answers K = string -- Q.Side unbound',
    'P1 MsgToString called only under an inactive {$IFDEF} in UCaller -> silent', 'P2 control: OnlyHere (own unit only) fires',
    'P3 control: InComment (other unit names it only in a plain comment) fires', 'S1 App2 reaches UShared via DCC_UnitSearchPath only -> UsedOnlyByApp2 withheld',
    'S2 stderr names the unindexed peer App2', 'S3 control: no search path to App1 -> UsedOnlyByApp2 fires, no peer line']);
  TDUnitX.RegisterTestFixture(TDLT170lV152TailsEng2Test);

end.