unit DLT.T4fs19.V156Hb5;

/// <summary>Twin of run_v156_HB5.ps1: `happens-before` grows program-level order, three presets (randomize, before-app-run, format-settings) and the call-graph pre-check. Every family is a set of fixture twins that differ by ONE construct and must give DIFFERENT verdicts (O program order, R before-app-run, F format-settings, K pre-check, V index vacuity, T help), so an engine that answers one verdict for everything fails.</summary>
/// <remarks>Twin of run_v156_HB5.ps1. The runner's 32 checks plus its 13 `I folder indexes` and 4 BASE checks, same labels, same conditions: each folder of tests\fixtures\v156-hb5 is indexed into its own scratch DB and `happens-before --json` is asked; verdict, exit code, reason and method codes are compared as the runner's Check-Verdict does. The runner's -BaseExe arm (the 1.56 HB4 engine: MAY for O1, no presets, routine bodies solved for K1) runs only when DLTESTER_HB5_BASE_EXE names an engine, else its 4 BASE checks are SKIPs exactly as the runner skips the arm without -BaseExe. The `I folder indexes` failure arm is asserted positively per folder. Spawns the private engine; no real DB. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_HB5.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19V156Hb5Test = class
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
    procedure T1S19V156Hb5Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4fs19.H1Common;

const
  Folders: array[0..12] of string = ('ord-yes', 'ord-no', 'ord-may', 'ord-init', 'ord-init-late', 'bar-yes', 'bar-no', 'bar-may', 'fs-yes', 'fs-no', 'fs-may', 'pre', 'pre-ctl');
  BaseIds: array[0..3] of string = (
    'BASE O1 the HB4 engine cannot order the program block: MAY',
    'BASE R1 the HB4 engine does not know --preset before-app-run',
    'BASE F1 the HB4 engine does not know --preset format-settings',
    'BASE K1 the HB4 engine solves routine bodies for the unreachable case');
  AllIds: array[0..48] of string = (
    'V1 ord-yes: the Randomize ref sits in the program block (no enclosing routine)',
    'O1 Randomize; RunGame in the program block',
    'O2 RunGame; Randomize (twin of O1, statements swapped)',
    'O3 if .. then Randomize; RunGame (twin of O1, conditional)',
    'O4 Randomize in an initialization section, Random from the program block',
    'O5 Random runs from an EARLIER initialization (twin of O4)',
    'O6 site: (the Randomize line) before call:RunGame',
    'O7 the same two events the other way round',
    'O8 site: of a line in an initialization section is placed by its section',
    'R1 LoadConfig; Application.Run',
    'R1b the answer names the preset and B = app-run:* with one site',
    'R2 Application.Run; LoadConfig (twin of R1, statements swapped)',
    'R3 if .. then LoadConfig; Application.Run (twin of R1, conditional)',
    'R4 before-app-run without --a -> exit 2',
    'R5 before-app-run with --b -> exit 2',
    'R6 a preset that names both events still refuses --a -> exit 2',
    'R7 the event app-run:<program> by name',
    'R8 app-run: of a program the index does not hold -> exit 2',
    'R9 a program without Application.Run: nothing to judge',
    'V2 fs-yes: the index holds one UNRESOLVED write(-through) ref of FormatSettings',
    'F1 FormatSettings.X:= ..; FloatToStr',
    'F1b A = extwrite:FormatSettings, limit matched-by-name',
    'F2 nothing writes FormatSettings (twin of F1)',
    'F3 the write is in another routine (twin of F1)',
    'F4 extwrite: and an extcall: name list as plain events',
    'F4b the list is normalised: extcall:StrToFloat,FloatToStr',
    'F5 a list that leaves the one call out has no B site',
    'K1 no routine that performs A reaches B',
    'K1b answered by the pre-check: limit pre-check, 0 routine bodies solved',
    'K2 Boot calls SeedIt, then Roll (twin of K1): the pre-check must not refute',
    'K2b no pre-check limit on the twin',
    'T1 --help lists the three presets and the new event kinds',
    'I ord-yes indexes', 'I ord-no indexes', 'I ord-may indexes', 'I ord-init indexes', 'I ord-init-late indexes',
    'I bar-yes indexes', 'I bar-no indexes', 'I bar-may indexes', 'I fs-yes indexes', 'I fs-no indexes',
    'I fs-may indexes', 'I pre indexes', 'I pre-ctl indexes',
    'BASE O1 the HB4 engine cannot order the program block: MAY',
    'BASE R1 the HB4 engine does not know --preset before-app-run',
    'BASE F1 the HB4 engine does not know --preset format-settings',
    'BASE K1 the HB4 engine solves routine bodies for the unreachable case');

type
  /// <summary>The answer of one happens-before call (the runner's Lane-Ask).</summary>
  THb5Ans = record
    Rc: Integer;
    Err: string;
    Out: string;
    J: TJSONValue;
  end;

  /// <summary>One fixture folder indexed into its own DB (the runner's Lane-Index).</summary>
  THb5Idx = record
    Rc: Integer;
    Db: string;
    Dir: string;
  end;

  /// <summary>Indexes fixture folders and asks happens-before with one engine; owns every parsed answer.</summary>
  THb5Run = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FExe: string;
    FTag: string;
    FKeep: TObjectList<TJSONValue>;
    FIdx: TDictionary<string, THb5Idx>;
  public
    /// <summary>Creates a run over a scratch folder, a recorder and an engine.</summary>
    /// <param name="pFx">Scratch folder; not owned.</param>
    /// <param name="pRec">Recorder; not owned.</param>
    /// <param name="pExe">Engine exe to spawn.</param>
    /// <param name="pTag">DB name tag (separates the base engine's DBs).</param>
    constructor Create(pFx: TC4Fx; pRec: TC4Rec; const pExe, pTag: string);
    /// <summary>Frees the parsed answers.</summary>
    destructor Destroy; override;
    /// <summary>Copies a fixture folder and indexes it (once per folder).</summary>
    /// <param name="pFolder">Sub folder of tests\fixtures\v156-hb5.</param>
    /// <returns>Index exit code, DB, folder.</returns>
    function Index(const pFolder: string): THb5Idx;
    /// <summary>Runs `happens-before` with the arguments.</summary>
    /// <param name="pArgs">Arguments after the verb.</param>
    /// <returns>The answer.</returns>
    function Ask(const pArgs: array of string): THb5Ans;
    /// <summary>The runner's Ask-Preset: index the folder, ask with the extra arguments plus --db and --json.</summary>
    /// <param name="pFolder">Fixture folder.</param>
    /// <param name="pMore">Preset arguments.</param>
    /// <returns>The answer.</returns>
    function Preset(const pFolder: string; const pMore: array of string): THb5Ans;
    /// <summary>The runner's Check-Verdict.</summary>
    /// <param name="pName">Check label.</param>
    /// <param name="pAns">The answer.</param>
    /// <param name="pVerdict">YES, NO or MAY.</param>
    /// <param name="pReason">Wanted reason code or empty.</param>
    /// <param name="pMethod">Wanted method code or empty.</param>
    procedure Verdict(const pName: string; const pAns: THb5Ans; const pVerdict: string; const pReason: string = ''; const pMethod: string = '');
  end;

constructor THb5Run.Create(pFx: TC4Fx; pRec: TC4Rec; const pExe, pTag: string);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FExe:= pExe;
  FTag:= pTag;
  FKeep:= TObjectList<TJSONValue>.Create(True);
  FIdx:= TDictionary<string, THb5Idx>.Create;
end;

destructor THb5Run.Destroy;
begin
  FIdx.Free;
  FKeep.Free;
  inherited Destroy;
end;

function THb5Run.Index(const pFolder: string): THb5Idx;
begin
  if FIdx.TryGetValue(pFolder, Result) then
    Exit;
  Result.Dir:= FFx.P(FTag + 'fx-' + pFolder);
  Result.Db:= FFx.P(FTag + 'hb5-' + pFolder + '.sqlite');
  FFx.CopyFixture('tests\fixtures\v156-hb5\' + pFolder, FTag + 'fx-' + pFolder);
  Result.Rc:= TDLProcess.Run(FExe, ['index', Result.Dir, '--db', Result.Db], FFx.Work).ExitCode;
  FIdx.Add(pFolder, Result);
end;

function THb5Run.Ask(const pArgs: array of string): THb5Ans;
begin
  var A: TArray<string>:= ['happens-before'];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run(FExe, A, FFx.Work);
  Result.Rc:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.J:= nil;
  if Trim(R.StdOut) <> '' then
    Result.J:= TJSONObject.ParseJSONValue(Trim(R.StdOut));
  if Result.J <> nil then
    FKeep.Add(Result.J);
end;

function THb5Run.Preset(const pFolder: string; const pMore: array of string): THb5Ans;
begin
  var Ix: THb5Idx:= Index(pFolder);
  var A: TArray<string>:= nil;
  for var S: string in pMore do
    A:= A + [S];
  Result:= Ask(A + ['--db', Ix.Db, '--json']);
end;

procedure THb5Run.Verdict(const pName: string; const pAns: THb5Ans; const pVerdict, pReason, pMethod: string);
begin
  var V: string:= (if pAns.J <> nil then JText(pAns.J, 'verdict') else '(no JSON)');
  var WantRc: Integer:= (if pVerdict = 'YES' then 0 else 1);
  var Ok: Boolean:= (V = pVerdict) and (pAns.Rc = WantRc);
  if pReason <> '' then
    Ok:= Ok and ArrHas(pAns.J, 'reasons', pReason);
  if pMethod <> '' then
    Ok:= Ok and ArrHas(pAns.J, 'methods', pMethod);
  FRec.Add(pName, Ok, Format('verdict=%s rc=%d (want %s rc=%d reason %s method %s) %s', [V, pAns.Rc, pVerdict, WantRc, pReason, pMethod, Trim(pAns.Err)]));
end;

procedure TDLT4fs19V156Hb5Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-hb5');
  var Run: THb5Run:= THb5Run.Create(Fx, FRec, TT3.Exe, '');
  try
    var Rnd: TArray<string>:= ['--preset', 'randomize'];
    var Bar: TArray<string>:= ['--preset', 'before-app-run', '--a', 'call:uCfg.LoadConfig'];
    var Fs: TArray<string>:= ['--preset', 'format-settings'];

    // ---- RED of the lane, on request (-BaseExe)
    var BaseExe: string:= GetEnvironmentVariable('DLTESTER_HB5_BASE_EXE');
    if BaseExe = '' then
    begin
      for var Id: string in BaseIds do
        FRec.Add(Id, True, 'SKIP-ARM: no -BaseExe (DLTESTER_HB5_BASE_EXE) given');
    end
    else
    begin
      var Base: THb5Run:= THb5Run.Create(Fx, FRec, BaseExe, 'b-');
      try
        var B: THb5Ans:= Base.Preset('ord-yes', Rnd);
        Base.Verdict(BaseIds[0], B, 'MAY');
        B:= Base.Preset('bar-yes', Bar);
        FRec.Add(BaseIds[1], (B.Rc = 2) and (B.J = nil), 'rc=' + IntToStr(B.Rc) + ' ' + Trim(B.Err));
        B:= Base.Preset('fs-yes', Fs);
        FRec.Add(BaseIds[2], (B.Rc = 2) and (B.J = nil), 'rc=' + IntToStr(B.Rc));
        B:= Base.Preset('pre', Rnd);
        FRec.Add(BaseIds[3], (B.J <> nil) and (StrToIntDef(JText(B.J, 'budget.routines'), 0) > 0) and not ArrHas(B.J, 'limits', 'pre-check'), 'routines=' + JText(B.J, 'budget.routines'));
      finally
        Base.Free;
      end;
    end;

    // ---- O: program order
    var O1: THb5Ans:= Run.Preset('ord-yes', Rnd);
    var V: TTwinRows:= TTwinKit.Sql(Fx, Run.Index('ord-yes').Db, 'SELECT r.name_text, r.enclosing_symbol_id FROM refs r WHERE r.name_text = ''Randomize'' AND r.symbol_id IS NULL', '1000');
    FRec.Add(AllIds[0], (V.Count = 1) and (V.Cell(0, 'enclosing_symbol_id') = ''), 'rows=' + IntToStr(V.Count));
    Run.Verdict(AllIds[1], O1, 'YES', '', 'program-order');
    Run.Verdict(AllIds[2], Run.Preset('ord-no', Rnd), 'NO', 'b-first', 'program-order');
    Run.Verdict(AllIds[3], Run.Preset('ord-may', Rnd), 'MAY');
    Run.Verdict(AllIds[4], Run.Preset('ord-init', Rnd), 'YES', '', 'program-order');
    Run.Verdict(AllIds[5], Run.Preset('ord-init-late', Rnd), 'NO', 'b-first', 'program-order');
    var Ix1: THb5Idx:= Run.Index('ord-yes');
    var Ix4: THb5Idx:= Run.Index('ord-init');
    var Dpr: string:= TPath.Combine(Ix1.Dir, 'OrdYes.dpr');
    Run.Verdict(AllIds[6], Run.Ask(['--a', 'site:' + Dpr + ':10', '--b', 'call:uOrdGame.RunGame', '--db', Ix1.Db, '--json']), 'YES', '', 'program-order');
    Run.Verdict(AllIds[7], Run.Ask(['--a', 'call:uOrdGame.RunGame', '--b', 'site:' + Dpr + ':10', '--db', Ix1.Db, '--json']), 'NO', 'b-first', 'program-order');
    Run.Verdict(AllIds[8], Run.Ask(['--a', 'site:' + TPath.Combine(Ix4.Dir, 'uSeed.pas') + ':10', '--b', 'extcall:Random', '--db', Ix4.Db, '--json']), 'YES', '', 'program-order');

    // ---- R: --preset before-app-run
    var R1: THb5Ans:= Run.Preset('bar-yes', Bar);
    Run.Verdict(AllIds[9], R1, 'YES', '', 'program-order');
    FRec.Add(AllIds[10], (R1.J <> nil) and (JText(R1.J, 'preset') = 'before-app-run') and (JText(R1.J, 'b.event') = 'app-run:*') and (ArrLen(R1.J, 'b.sites') = 1), 'b=' + JText(R1.J, 'b.event'));
    Run.Verdict(AllIds[11], Run.Preset('bar-no', Bar), 'NO', 'b-first', 'program-order');
    Run.Verdict(AllIds[12], Run.Preset('bar-may', Bar), 'MAY', 'a-not-on-every-path');
    var Ixr: THb5Idx:= Run.Index('bar-yes');
    var X: THb5Ans:= Run.Ask(['--preset', 'before-app-run', '--db', Ixr.Db]);
    FRec.Add(AllIds[13], (X.Rc = 2) and Rx(X.Err, '--a'), 'rc=' + IntToStr(X.Rc));
    X:= Run.Ask(['--preset', 'before-app-run', '--a', 'call:uCfg.LoadConfig', '--b', 'extcall:Random', '--db', Ixr.Db]);
    FRec.Add(AllIds[14], X.Rc = 2, 'rc=' + IntToStr(X.Rc));
    X:= Run.Ask(['--preset', 'randomize', '--a', 'call:uCfg.LoadConfig', '--db', Ixr.Db]);
    FRec.Add(AllIds[15], (X.Rc = 2) and Rx(X.Err, 'both events'), 'rc=' + IntToStr(X.Rc));
    Run.Verdict(AllIds[16], Run.Ask(['--a', 'call:uCfg.LoadConfig', '--b', 'app-run:BarYes', '--db', Ixr.Db, '--json']), 'YES', '', 'program-order');
    X:= Run.Ask(['--a', 'call:uCfg.LoadConfig', '--b', 'app-run:NoSuchProgram', '--db', Ixr.Db]);
    FRec.Add(AllIds[17], (X.Rc = 2) and Rx(X.Err, 'no program'), 'rc=' + IntToStr(X.Rc));
    Run.Verdict(AllIds[18], Run.Ask(['--preset', 'before-app-run', '--a', 'extcall:Randomize', '--db', Ix1.Db, '--json']), 'MAY', 'no-b-site');

    // ---- F: --preset format-settings
    var F1: THb5Ans:= Run.Preset('fs-yes', Fs);
    var Ixf: THb5Idx:= Run.Index('fs-yes');
    V:= TTwinKit.Sql(Fx, Ixf.Db, 'SELECT r.kind, r.symbol_id FROM refs r WHERE r.name_text = ''FormatSettings'' AND r.kind IN (''write'', ''write-through'')', '1000');
    FRec.Add(AllIds[19], (V.Count = 1) and (V.Cell(0, 'symbol_id') = ''), 'rows=' + IntToStr(V.Count));
    Run.Verdict(AllIds[20], F1, 'YES', '', 'same-routine');
    FRec.Add(AllIds[21], (F1.J <> nil) and (JText(F1.J, 'a.event') = 'extwrite:FormatSettings') and ArrHas(F1.J, 'limits', 'matched-by-name'), 'a=' + JText(F1.J, 'a.event'));
    Run.Verdict(AllIds[22], Run.Preset('fs-no', Fs), 'NO', 'a-never-happens');
    Run.Verdict(AllIds[23], Run.Preset('fs-may', Fs), 'MAY');
    var F4: THb5Ans:= Run.Ask(['--a', 'extwrite:FormatSettings', '--b', 'extcall:StrToFloat, SysUtils.FloatToStr', '--db', Ixf.Db, '--json']);
    Run.Verdict(AllIds[24], F4, 'YES', '', 'same-routine');
    FRec.Add(AllIds[25], (F4.J <> nil) and (JText(F4.J, 'b.event') = 'extcall:StrToFloat,FloatToStr'), 'b=' + JText(F4.J, 'b.event'));
    Run.Verdict(AllIds[26], Run.Ask(['--a', 'extwrite:FormatSettings', '--b', 'extcall:StrToFloat', '--db', Ixf.Db, '--json']), 'MAY', 'no-b-site');

    // ---- K: pre-check
    var K1: THb5Ans:= Run.Preset('pre', Rnd);
    Run.Verdict(AllIds[27], K1, 'MAY', 'a-in-other-routine');
    FRec.Add(AllIds[28], (K1.J <> nil) and ArrHas(K1.J, 'limits', 'pre-check') and (StrToIntDef(JText(K1.J, 'budget.routines'), -1) = 0) and (JudgedWhy(K1.J, '^pre-check') = 1),
      'limits / budget of the pre-check answer; routines=' + JText(K1.J, 'budget.routines'));
    var K2: THb5Ans:= Run.Preset('pre-ctl', Rnd);
    Run.Verdict(AllIds[29], K2, 'YES');
    FRec.Add(AllIds[30], (K2.J <> nil) and not ArrHas(K2.J, 'limits', 'pre-check'), 'the twin must not carry the pre-check limit');

    // ---- T: help
    var H: THb5Ans:= Run.Ask(['--help']);
    var HelpHas: TFunc<string, Boolean>:=
      function(pWord: string): Boolean
      begin
        Result:= Rx(H.Out, pWord);
      end;
    var HelpAll: Boolean:= True;
    for var W: string in ['randomize', 'before-app-run', 'format-settings', 'extwrite:', 'app-run:', 'program-order'] do
      HelpAll:= HelpAll and HelpHas(W);
    FRec.Add(AllIds[31], (H.Rc = 0) and HelpAll, 'rc=' + IntToStr(H.Rc));

    // the runner's `I <folder> indexes` failure arm, asserted positively for every folder
    for var N: Integer:= 0 to High(Folders) do
      FRec.Add('I ' + Folders[N] + ' indexes', Run.Index(Folders[N]).Rc = 0, 'rc=' + IntToStr(Run.Index(Folders[N]).Rc));
  finally
    Run.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs19V156Hb5Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19V156Hb5Test.T1S19V156Hb5Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= nil;
  for var S: string in AllIds do
    Ids:= Ids + [S];
  TC4Registry.Add('T1S19V156Hb5Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs19V156Hb5Test);

end.
