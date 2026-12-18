unit DLT.T4e9.InitapiOrder;

/// <summary>Twin of run_v152_INITAPI_order.ps1: lane INITAPI (1.52): ProgramInitOrders / InitializesBefore, the init-order API the happens-before roots and the finalization-order planner build on: P1 order C,B,A,D (reliable), the same order as init-order-hazard and as the compiler (P1.exe built and run), P2 order Y,V,W,X unreliable at X.pas, before / not-before / config-dependent / unplaced verdicts per program and for every program.</summary>
/// <remarks>FIXDCC: the InitApiHarness (dcc64 -B with the CLI search paths) and the fixture program P1.dpr are built through TT4e9.GatedBat in scratch (the fixture is copied there; the tree is not written). The runner exits 2 when a build fails; here the build failure fails every id with the compile tail. rsvars.bat missing -> the runner has no SKIP branch (it dies at the first build); the twin SKIPs every id. 14 checks -> 14 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_INITAPI_order.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9InitapiOrderTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9InitapiOrderCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  System.DateUtils,
  System.Math,
  DLT.Process,
  DLT.Engine,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  FIXTURE = 'tests\fixtures\v152-initapi';
  NAMES: array[0..13] of string = (
    'c1 P1 order C,B,A,D, reliable, program block', 'c2 init-order-hazard''s order (A after C in P1.dpr) equals the API''s',
    'c3 P1.exe initializes in the API''s order', 'c4 P2 order Y,V,W,X, unreliable at X.pas', 'c5 P1 C before A',
    'c5 P1 A not before C', 'c5 P1 A not before itself', 'c6 P2 W/Y config-dependent: X reaches W',
    'c7 CONTROL P2 Y before V, X does not decide', 'c8 unknown unit unplaced', 'c8 unit P1 does not reach unplaced',
    'c8 unknown program unplaced', 'c9 every program: C before A', 'c9 every program: W/Y config-dependent');
  PAIRS: array[0..9] of string = ('P1:C:A', 'P1:A:C', 'P1:A:A', 'P2:W:Y', 'P2:Y:V', 'P1:NoSuch:A', 'P1:W:A', 'P9:C:A', ':C:A', ':W:Y');
  ENGINE_CALL_MS = 180000; { longest one engine call of this twin: index of two tiny programs, lint-all of one rule }
  CHILD_MS = 120000; { longest the built harness / P1.exe may run }
  ORDER_FIELDS = 6;  // dl:ok unused-global@c9d0 -- REVIEWED 2026-12-08 DTEST4E-LINT: kept for 1:1 parity with the runner helper set; the runner names it, this twin may drop out of use
  F_UNITS = 5;

function Ids: TArray<string>;
begin
  Result:= [];
  for var N: string in NAMES do
    Result:= Result + [N];
end;

// the harness lines (ORDER|prog|... / PAIR|prog|a|b|verdict) of one run
function OrderOf(const pRaw: TArray<string>; const pProg: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pRaw do
    if L.StartsWith('ORDER|' + pProg + '|', True) then
      Result:= Result + [L];
end;

function FieldsOf(const pRows: TArray<string>): TArray<string>;
begin
  if Length(pRows) = 1 then  // dl:ok ifthen-to-if-expression@8d32 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner IfThen shape one-to-one
    Result:= pRows[0].Split(['|'])
  else
    Result:= ['', '', '', '', '', ''];
end;

function Pair(const pRaw: TArray<string>; const pKey: string): string;
begin
  var P: TArray<string>:= pKey.Split([':']);
  var Hits: TArray<string>:= [];
  for var L: string in pRaw do
    if L.StartsWith(Format('PAIR|%s|%s|%s|', [P[0], P[1], P[2]]), True) then
      Hits:= Hits + [L];
  if Length(Hits) <> 1 then
    Exit('<missing>');
  Result:= Hits[0].Split(['|'])[4];
end;

function IdxOf(const pList: TArray<string>; const pItem: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pList) do
    if pList[I] = pItem then
      Exit(I);
end;

procedure TDLT4e9InitapiOrderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9initapi');
  TDLEngine.ExeTimeoutMs:= ENGINE_CALL_MS; { TWINTIMEOUT 1.71: a hung engine fails the twin in minutes, not after 30 min per call }
  try
    try
      var Fix: string:= TDLPaths.Repo(FIXTURE);
      var Src: string:= Fx.P('order');
      var DcuDir: string:= Fx.P('dcu');
      var OutDir: string:= Fx.P('out');
      Fx.CopyFixture(FIXTURE + '\order', 'order');
      TDirectory.CreateDirectory(DcuDir);
      TDirectory.CreateDirectory(OutDir);
      var Db: string:= Fx.P('initapi.sqlite');
      var Ix: TC4Res:= Fx.Run(['index', Src, '--db', Db]);
      if Ix.Code <> 0 then
        raise ET4e9.Create('FATAL: index of the order fixture exited ' + IntToStr(Ix.Code) + ': ' + TT4e9.Tail(Ix.Out, 4));
      var B: TDLProcResult:= TT4e9.GatedBat(Fx.Work, 'build_InitApiHarness.bat', ['cd /d "' + Fix + '"',
        'dcc64 -B ' + TT4e9.CliDccArgs + ' -E"' + OutDir + '" -NU"' + DcuDir + '" InitApiHarness.dpr']);
      if not C4Rx(B.StdOut, 'BUILD_EXITCODE=0') then
        raise ET4e9.Create('FATAL: InitApiHarness.dpr did not compile: ' + TT4e9.Tail(B.StdOut, 4));  // dl:ok magic-literal@5efa -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      TT4e9.CopyTreeSitterDlls(OutDir);
      var HArgs: TArray<string>:= [Db];
      for var Pr: string in PAIRS do
        HArgs:= HArgs + [Pr];
      var Hr: TDLProcResult:= TDLProcess.Run(TPath.Combine(OutDir, 'InitApiHarness.exe'), HArgs, Fx.Work, CHILD_MS);
      if Hr.TimedOut then
        raise ET4e9.CreateFmt('FATAL: InitApiHarness.exe killed after %d ms (hung)', [CHILD_MS]);
      var Raw: TArray<string>:= TT4e9.Lines(Hr.Both);

      var O1: TArray<string>:= OrderOf(Raw, 'P1.dpr');
      var F1: TArray<string>:= FieldsOf(O1);
      FRec.Add(NAMES[0], (Length(O1) = 1) and (F1[F_UNITS] = 'C,B,A,D') and (F1[2] = '0') and (F1[4] = 'yes'), 'got ' + string.Join(' / ', O1));

      // c2: second engine call -- the order init-order-hazard walks
      Fx.OutOnly:= True;
      var Lj: string:= string.Join(#10, TT4e9.Lines(Fx.Run(['lint-all', '--db', Db, '--rule', 'init-order-hazard', '--json']).Out));
      var Hz: Integer:= 0;
      var LintSays: Boolean:= False;
      var Jv: TJSONValue:= TJSONObject.ParseJSONValue(Lj.Substring(Max(0, Lj.IndexOf('['))));
      try
        if Jv is TJSONArray then
          for var E: TJSONValue in TJSONArray(Jv) do
            if SameText(TPath.GetFileName(C4Str(E, 'file_path')), 'C.pas') and C4Rx(C4Str(E, 'message'), 'A\.GVal') then
            begin
              Inc(Hz);
              if Hz = 1 then
              begin
                var M: TMatch:= TRegEx.Match(C4Str(E, 'message'), 'but (\w+) initializes after (\w+) in (\S+):');
                LintSays:= M.Success and (M.Groups[1].Value = 'A') and (M.Groups[2].Value = 'C') and (M.Groups[3].Value = 'P1.dpr');
              end;
            end;
      finally
        Jv.Free;
      end;
      var ApiUnits: TArray<string>:= F1[F_UNITS].Split([',']);
      FRec.Add(NAMES[1], LintSays and (IdxOf(ApiUnits, 'C') < IdxOf(ApiUnits, 'A')) and (Length(ApiUnits) = 4),  // dl:ok magic-literal@0224 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
        Format('hazard rows: %d', [Hz]));

      // c3: the compiler's order -- build and run the fixture program
      var POut: string:= Fx.P('p1out');
      var PDcu: string:= Fx.P('p1dcu');
      TDirectory.CreateDirectory(POut);
      TDirectory.CreateDirectory(PDcu);
      B:= TT4e9.GatedBat(Fx.Work, 'build_P1.bat', ['cd /d "' + Src + '"', 'dcc64 -B -NSSystem -E"' + POut + '" -NU"' + PDcu + '" P1.dpr']);
      if not C4Rx(B.StdOut, 'BUILD_EXITCODE=0') then
        raise ET4e9.Create('FATAL: P1.dpr did not compile: ' + TT4e9.Tail(B.StdOut, 4));  // dl:ok magic-literal@05a7 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      var Ran: string:= '';
      var Pr1: TDLProcResult:= TDLProcess.Run(TPath.Combine(POut, 'P1.exe'), [], Fx.Work, CHILD_MS);
      if Pr1.TimedOut then
        raise ET4e9.CreateFmt('FATAL: P1.exe killed after %d ms (hung)', [CHILD_MS]);
      for var L: string in TT4e9.Lines(Pr1.Both) do
        if L.StartsWith('INIT ', True) then
          Ran:= Ran + (if Ran = '' then '' else ',') + L.Split([' '])[1];
      FRec.Add(NAMES[2], Ran = F1[F_UNITS], Format('exe ''%s'', api ''%s''', [Ran, F1[F_UNITS]]));

      var O2: TArray<string>:= OrderOf(Raw, 'P2.dpr');
      var F2: TArray<string>:= FieldsOf(O2);
      FRec.Add(NAMES[3], (Length(O2) = 1) and (F2[F_UNITS] = 'Y,V,W,X') and (F2[2] = '1') and F2[3].StartsWith('X.pas:', True),
        'got ' + string.Join(' / ', O2));

      FRec.Add(NAMES[4], SameText(Pair(Raw, 'P1:C:A'), 'before'), Pair(Raw, 'P1:C:A'));
      FRec.Add(NAMES[5], SameText(Pair(Raw, 'P1:A:C'), 'not-before'), Pair(Raw, 'P1:A:C'));
      FRec.Add(NAMES[6], SameText(Pair(Raw, 'P1:A:A'), 'not-before'), Pair(Raw, 'P1:A:A'));
      FRec.Add(NAMES[7], SameText(Pair(Raw, 'P2:W:Y'), 'config-dependent'), Pair(Raw, 'P2:W:Y'));
      FRec.Add(NAMES[8], SameText(Pair(Raw, 'P2:Y:V'), 'before'), Pair(Raw, 'P2:Y:V'));
      FRec.Add(NAMES[9], SameText(Pair(Raw, 'P1:NoSuch:A'), 'unplaced'), Pair(Raw, 'P1:NoSuch:A'));
      FRec.Add(NAMES[10], SameText(Pair(Raw, 'P1:W:A'), 'unplaced'), Pair(Raw, 'P1:W:A'));
      FRec.Add(NAMES[11], SameText(Pair(Raw, 'P9:C:A'), 'unplaced'), Pair(Raw, 'P9:C:A'));
      FRec.Add(NAMES[12], SameText(Pair(Raw, ':C:A'), 'before'), Pair(Raw, ':C:A'));
      FRec.Add(NAMES[13], SameText(Pair(Raw, ':W:Y'), 'config-dependent'), Pair(Raw, ':W:Y'));
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    TDLEngine.ExeTimeoutMs:= 0;
    Fx.Free;
  end;
end;

procedure TDLT4e9InitapiOrderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9InitapiOrderTest.TT4e9InitapiOrderCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9InitapiOrderCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9InitapiOrderTest);

end.