unit DLT.T4fS10.ExtResTails;

/// <summary>Twin of run_v1523_EXT-RES-TAILS.ps1: the two tails 1.52 TAILS-ENG2 left open. A: `var X:= L[K]` where L's type declares NO default indexed property itself but an ANCESTOR does (library TObjectList of T, a generic pass-through, the project's own generic base, an own base two levels up) types X as the element so `X.Side` binds, and the two negatives (a swapped type-argument order, a TList of string) stay unbound. S: an UNINDEXED .groupproj peer that reaches a unit through a $(MACRO) search-path entry (an IDE Environment Variable, or the process environment) makes the unused-global verdict undecidable (withheld, stderr names the peer), and with the macro undefined it fires.</summary>
/// <remarks>11 checks as the runner (1:1), run once in SetupFixture. The A fixture is indexed by the spawned private engine (`sql --json` rows are positional); the S fixture is the repo's tests\lint\xproj, App1 indexed into a scratch index and App2 left unindexed, with the IDE registry replaced through DRAGLINT_TEST_BDS_REGISTRY and DLPEERSHARED set in the process environment for S3 (both restored). Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_EXT-RES-TAILS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10ExtResTailsTest = class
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
    procedure T1ExtResTailsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  SideReceivers = 6;
  BdsEnv = 'DRAGLINT_TEST_BDS_REGISTRY';
  PeerEnv = 'DLPEERSHARED';
  Ancestors =
    'unit uAnc;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Generics.Collections;'#13#10#13#10'type'#13#10'  TBranch = class'#13#10'  public'#13#10'    Side: string;'#13#10'  end;'#13#10#13#10 +
    '  TBase<V> = class'#13#10'  private'#13#10'    function GetItem(AIndex: Integer): V;'#13#10'  public'#13#10'    property Items[AIndex: Integer]: V read GetItem; default;'#13#10'  end;'#13#10#13#10 +
    '  TDerived<T> = class(TBase<T>)'#13#10'  end;'#13#10#13#10'  TSwap<A, B> = class(TBase<B>)'#13#10'  end;'#13#10#13#10 +
    '  TBranchList = class'#13#10'  private'#13#10'    function GetB(AIndex: Integer): TBranch;'#13#10'  public'#13#10'    property B[AIndex: Integer]: TBranch read GetB; default;'#13#10'  end;'#13#10#13#10 +
    '  TMid = class(TBranchList)'#13#10'  end;'#13#10#13#10'  TSub = class(TMid)'#13#10'  end;'#13#10#13#10'  TBranchObjs = class(TObjectList<TBranch>)'#13#10'  end;'#13#10#13#10 +
    '  TOwn<T: class> = class(TObjectList<T>)'#13#10'  end;'#13#10#13#10'  TNames = class(TList<string>)'#13#10'  end;'#13#10#13#10 +
    'procedure Go(const L: TBranchObjs; const O: TOwn<TBranch>; const Dv: TDerived<TBranch>; const Sb: TSub;'#13#10'  const Sw: TSwap<TBranch, string>; const Nm: TNames);'#13#10#13#10 +
    'implementation'#13#10#13#10'function TBase<V>.GetItem(AIndex: Integer): V;'#13#10'begin'#13#10'  Result:= Default(V);'#13#10'end;'#13#10#13#10 +
    'function TBranchList.GetB(AIndex: Integer): TBranch;'#13#10'begin'#13#10'  Result:= nil;'#13#10'end;'#13#10#13#10 +
    'procedure Go(const L: TBranchObjs; const O: TOwn<TBranch>; const Dv: TDerived<TBranch>; const Sb: TSub;'#13#10'  const Sw: TSwap<TBranch, string>; const Nm: TNames);'#13#10'begin'#13#10 +
    '  var X:= L[0];'#13#10'  X.Side:= ''a1'';'#13#10'  var Y:= O[0];'#13#10'  Y.Side:= ''a2'';'#13#10'  var Z:= Dv[0];'#13#10'  Z.Side:= ''a3'';'#13#10'  var U:= Sb[0];'#13#10'  U.Side:= ''a4'';'#13#10 +
    '  var K:= Sw[0];'#13#10'  K.Side:= ''a5'';'#13#10'  var N:= Nm[0];'#13#10'  N.Side:= ''a6'';'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  TLintS = record
    Count: Integer;
    Hits: Integer;
    Err: string;
  end;

function PeerLines(const pErr: string): Integer;
begin
  Result:= 0;
  for var L: string in pErr.Replace(#13#10, #10).Split([#10]) do
    if TT4S10.Rx(L, 'App2') and TT4S10.Rx(L, 'no index') then Inc(Result);
end;

function JStrEsc(const pText: string): string;
begin
  Result:= pText.Replace('\', '\\');
end;

procedure TDLT4fS10ExtResTailsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var SavedBds: string:= GetEnvironmentVariable(BdsEnv);
  var SavedPeer: string:= GetEnvironmentVariable(PeerEnv);
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-extres');
  try
    { the names stand in the interface part (2.18) }
    Fx.Put('drag-lint-lint.json', '{"params":{"unused-global":{"sections":"all"}}}');
    try
      // A: default indexer declared on an ancestor
      var G: string:= Fx.P('a');
      TDirectory.CreateDirectory(G);
      TFile.WriteAllText(TPath.Combine(G, 'uAnc.pas'), Ancestors);
      var GDb: string:= TT4fDb.Guard(Fx.P('a.sqlite'));
      TT4S10.Eng(['index', G, '--db', GDb], Fx.Work);
      var Bound: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
      try
        for var Row: TArray<string> in TT4S10.SqlRows(GDb, 'SELECT r.receiver_text AS rcv, s.qualified_name AS target FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
          'WHERE r.name_text = ''Side'' AND r.receiver_text IS NOT NULL AND r.receiver_text <> ''''', Fx.Work) do
          if Row[1] <> '' then Bound.AddOrSetValue(Row[0], Row[1])
          else if not Bound.ContainsKey(Row[0]) then Bound.Add(Row[0], '');
        var Keys: TArray<string>:= Bound.Keys.ToArray;
        TArray.Sort<string>(Keys, TIStringComparer.Ordinal);
        FRec.Add('A0 sanity: six Side receivers read back', Bound.Count = SideReceivers, 'got=' + string.Join(',', Keys));
        var Got: TFunc<string, string>:= function(pRcv: string): string
          begin
            if not Bound.TryGetValue(pRcv, Result) then Result:= '';
          end;
        FRec.Add('A1 TBranchObjs = class(TObjectList<TBranch>): var X:= L[0] -> X.Side binds', SameText(Got('X'), 'uAnc.TBranch.Side'), 'got=''' + Got('X') + '''');
        FRec.Add('A2 TOwn<T> = class(TObjectList<T>), TOwn<TBranch>: var Y:= O[0] -> Y.Side binds', SameText(Got('Y'), 'uAnc.TBranch.Side'), 'got=''' + Got('Y') + '''');
        FRec.Add('A3 TDerived<T> = class(TBase<T>) (own generic base default): Z.Side binds', SameText(Got('Z'), 'uAnc.TBranch.Side'), 'got=''' + Got('Z') + '''');
        FRec.Add('A4 TSub -> TMid -> TBranchList (own default two levels up): U.Side binds', SameText(Got('U'), 'uAnc.TBranch.Side'), 'got=''' + Got('U') + '''');
        FRec.Add('A5 negative: TSwap<TBranch, string> = class(TBase<B>) answers string -- K.Side unbound', not SameText(Got('K'), 'uAnc.TBranch.Side'), 'got=''' + Got('K') + '''');
        FRec.Add('A6 negative: TNames = class(TList<string>) answers string -- N.Side unbound', not SameText(Got('N'), 'uAnc.TBranch.Side'), 'got=''' + Got('N') + '''');
      finally
        Bound.Free;
      end;

      // S: unindexed peer reaching a unit via a macro / library search path
      var X: string:= Fx.P('x');
      Fx.CopyFixture('tests\lint\xproj', 'x');
      var P1: string:= TPath.Combine(X, 'App1\App1.dproj');
      var Real1: string:= TT4fDb.Guard(TPath.Combine(X, 'App1\_D-RAG\App1.sqlite'));
      TDirectory.CreateDirectory(TPath.GetDirectoryName(Real1));
      var Ix: TDLProcResult:= TT4S10.Eng(['index', '--project', P1, '--db', Real1], Fx.Work);
      if Ix.ExitCode <> 0 then raise EInOutError.Create('index App1 failed' + #10 + Ix.Both);
      var D2: string:= TPath.Combine(X, 'App2\App2.dproj');
      var Pr2: string:= TPath.Combine(X, 'App2\App2.dpr');
      var Sd: string:= TRegEx.Replace(TFile.ReadAllText(D2), '^\s*<DCCReference Include="\.\.\\App1\\UShared\.pas"/>\r?\n', '', [roMultiLine, roIgnoreCase]);
      var Sp: string:= TRegEx.Replace(TFile.ReadAllText(Pr2), 'UShared in ''\.\.\\App1\\UShared\.pas'',', 'UShared,', [roIgnoreCase]);
      var WithMacro: string:= StringReplace(Sd, '<Base>true</Base></PropertyGroup>',
        '<Base>true</Base></PropertyGroup><PropertyGroup><DCC_UnitSearchPath>$(DLPEERSHARED);$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>', [rfReplaceAll, rfIgnoreCase]);
      var Utf8: TEncoding:= TUTF8Encoding.Create(False);
      try
        TFile.WriteAllText(Pr2, Sp, Utf8);
        var App1Dir: string:= TPath.Combine(X, 'App1');
        var Fixture: string:= Fx.P('bds.json');
        var SetBds: TProc<string, string>:= procedure(pEnvVars, pSearchPath: string)
          begin
            TFile.WriteAllText(Fixture, '{"37.0":{"RootDir":"C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0","Environment Variables":{' + pEnvVars + '},"Library":{"Win32":{"Search Path":"' +
              JStrEsc(pSearchPath) + '"},"Win64":{"Search Path":""}}}}', Utf8);
            SetEnvironmentVariable(PChar(BdsEnv), PChar(Fixture));
          end;
        var LintS: TFunc<TLintS>:= function: TLintS
          begin
            var R: TDLProcResult:= TT4S10.Eng(['lint-all', '--db', Real1, '--project', P1, '--json', '--no-stand-down', '--rule', 'unused-global'], Fx.Work);
            Result.Err:= R.StdErr;
            Result.Count:= 0;
            Result.Hits:= 0;
            var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
            try  // dl:ok nested-try-depth@ef1d -- REVIEWED 2026-12-09 DTEST4F: JSON ownership inside the per-file loop of the runner transcription; flattening would split the try/finally from the value it frees
              var Items: TArray<TJSONValue>:= nil;
              if J is TJSONArray then
                for var E: TJSONValue in TJSONArray(J) do Items:= Items + [E]
              else if J <> nil then Items:= [J];
              Result.Count:= Length(Items);
              for var E: TJSONValue in Items do
                if (E is TJSONObject) and (TJSONObject(E).GetValue('rule') <> nil) and SameText(TJSONObject(E).GetValue('rule').Value, 'unused-global') and
                  (TJSONObject(E).GetValue('message') <> nil) and TRegEx.IsMatch(TJSONObject(E).GetValue('message').Value, '\bUsedOnlyByApp2\b', [roIgnoreCase]) then Inc(Result.Hits);
            finally
              J.Free;
            end;
          end;
        TFile.WriteAllText(D2, WithMacro, Utf8);
        SetBds('"' + PeerEnv + '":"' + JStrEsc(App1Dir) + '"', '');
        var S1: TLintS:= LintS();
        FRec.Add('S1 App2 reaches UShared via $(DLPEERSHARED) on DCC_UnitSearchPath -> UsedOnlyByApp2 withheld', S1.Hits = 0, 'hits=' + IntToStr(S1.Hits));
        FRec.Add('S2 stderr names the unindexed peer App2', PeerLines(S1.Err) = 1, 'lines=' + IntToStr(PeerLines(S1.Err)));
        SetBds('', '');
        SetEnvironmentVariable(PChar(PeerEnv), PChar(App1Dir));
        var S3: TLintS:= LintS();
        SetEnvironmentVariable(PChar(PeerEnv), nil);
        FRec.Add('S3 $(DLPEERSHARED) from the process environment -> UsedOnlyByApp2 withheld', S3.Hits = 0, 'hits=' + IntToStr(S3.Hits) + ' total=' + IntToStr(S3.Count));
        var S4: TLintS:= LintS();
        FRec.Add('S4 control: $(DLPEERSHARED) undefined, no library path -> UsedOnlyByApp2 fires, no peer line', (S4.Hits = 1) and (PeerLines(S4.Err) = 0),
          'hits=' + IntToStr(S4.Hits) + ' lines=' + IntToStr(PeerLines(S4.Err)));
      finally
        Utf8.Free;
      end;
    finally
      SetEnvironmentVariable(PChar(BdsEnv), (if SavedBds = '' then nil else PChar(SavedBds)));
      SetEnvironmentVariable(PChar(PeerEnv), (if SavedPeer = '' then nil else PChar(SavedPeer)));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10ExtResTailsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10ExtResTailsTest.T1ExtResTailsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExtResTailsCheck', ['A0 sanity: six Side receivers read back', 'A1 TBranchObjs = class(TObjectList<TBranch>): var X:= L[0] -> X.Side binds',
    'A2 TOwn<T> = class(TObjectList<T>), TOwn<TBranch>: var Y:= O[0] -> Y.Side binds', 'A3 TDerived<T> = class(TBase<T>) (own generic base default): Z.Side binds',
    'A4 TSub -> TMid -> TBranchList (own default two levels up): U.Side binds', 'A5 negative: TSwap<TBranch, string> = class(TBase<B>) answers string -- K.Side unbound',
    'A6 negative: TNames = class(TList<string>) answers string -- N.Side unbound', 'S1 App2 reaches UShared via $(DLPEERSHARED) on DCC_UnitSearchPath -> UsedOnlyByApp2 withheld',
    'S2 stderr names the unindexed peer App2', 'S3 $(DLPEERSHARED) from the process environment -> UsedOnlyByApp2 withheld',
    'S4 control: $(DLPEERSHARED) undefined, no library path -> UsedOnlyByApp2 fires, no peer line']);
  TDUnitX.RegisterTestFixture(TDLT4fS10ExtResTailsTest);

end.
