unit DLT.T4ds2.GainVerb;

/// <summary>Twin of run_gain_verb.ps1 (XERJ item 1): reader verbs append one tab-separated line (ISO8601, verb, db tag, tokens_returned, units_avoided, bytes_avoided) to %LOCALAPPDATA%\drag-lint\usage.log and `gain` sums it. Checked: `context` appends exactly one line with the right fields; query --text / --name and find-callers each append one line; `gain --json` over a hand-written 3-line log returns the summed numbers per verb and per day, --since drops older lines, the text form has a TOTAL row; DRAGLINT_USAGE_LOG=0 writes nothing (the verb still answers); an unwritable LOCALAPPDATA changes neither output nor exit code; a missing log is an all-zero report.</summary>
/// <remarks>21 runner checks -> 21 tests, 1:1 (ids = the runner's Check names; the T1d size is not part of the id). Every engine call is a SPAWNED engine; LOCALAPPDATA is set in this process for each call and restored in a finally, DRAGLINT_USAGE_LOG likewise. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_gain_verb.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2GainVerbTest = class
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
    procedure T1GainCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

const
  ID_V = 'V fixture index was built';
  ID_T1 = 'T1 context appended exactly one usage line';
  ID_T1A = 'T1a the line has 6 tab-separated fields: iso, verb, db, tokens, units, bytes';
  ID_T1B = 'T1b verb = context, db tag = gain';
  ID_T1C = 'T1c tokens_returned > 0';
  ID_T1D = 'T1d bytes_avoided >= the target unit''s size';
  ID_T1E = 'T1e units_avoided counts the target unit AND the caller unit (2)';
  ID_T1F_TEXT = 'T1f ''query --text zzgainphrase'' appends one ''query'' line';
  ID_T1F_NAME = 'T1f ''query --name Save'' appends one ''query'' line';
  ID_T1F_CALLERS = 'T1f ''query find-callers --name'' appends one ''find-callers'' line';
  ID_T2 = 'T2 gain --json total: calls 3, tokens_returned 300, tokens_avoided 3000';
  ID_T2B = 'T2b ratio = tokens_avoided / tokens_returned = 10';
  ID_T2C = 'T2c by_verb context: 2 calls, 250 returned, 2500 avoided';
  ID_T2D = 'T2d by_day has 2 days: 2026-10-01 (2 calls) and 2026-10-02 (1 call)';
  ID_T2E = 'T2e --since 2026-10-02 keeps only the last line (1 call, 150 returned)';
  ID_T2F = 'T2f the text form has a TOTAL row with 3 calls, 300 returned, 3000 avoided';
  ID_T3 = 'T3 DRAGLINT_USAGE_LOG=0 writes no log line';
  ID_T3B = 'T3b POSITIVE CONTROL: the verb still answers with the log off';
  ID_T4 = 'T4 an unwritable log location leaves the exit code unchanged';
  ID_T4B = 'T4b POSITIVE CONTROL: and the verb still prints its bundle';
  ID_T5 = 'T5 missing log: gain --json total.calls = 0, exit 0';
  UNIT_W = 'unit uW;'#10'interface'#10'type'#10'  TW = class'#10'  public'#10'    class procedure Save(const AName: string);'#10'  end;'#10 +
    'implementation'#10'class procedure TW.Save(const AName: string);'#10'begin'#10'end;'#10'end.'#10;
  UNIT_USE = 'unit uUse;'#10'interface'#10'procedure Run;'#10'implementation'#10'uses uW;'#10'procedure Run;'#10'begin'#10 +
    '  TW.Save(''zzgainphrase a'');'#10'  TW.Save(''zzgainphrase b'');'#10'end;'#10'end.'#10;
  HAND_LOG = '2026-10-01T10:00:00Z'#9'context'#9'dbA'#9'100'#9'2'#9'4000'#13#10 +
    '2026-10-01T11:00:00Z'#9'query'#9'dbA'#9'50'#9'1'#9'2000'#13#10 +
    '2026-10-02T09:00:00Z'#9'context'#9'dbA'#9'150'#9'3'#9'6000'#13#10;
  CTX_TASK = 'modify uW.TW.Save';

type
  /// <summary>A scratch LOCALAPPDATA: the folder and the usage log inside it.</summary>
  TLocal = record
    Dir: string;
    Log: string;
  end;

/// <summary>The runner's Fresh-Local: points LOCALAPPDATA of this process at a new scratch folder.</summary>
function FreshLocal(pFx: TC4Fx; const pName: string): TLocal;
begin
  Result.Dir:= pFx.P(pName);
  TDirectory.CreateDirectory(Result.Dir);
  SetEnvironmentVariable('LOCALAPPDATA', PChar(Result.Dir));
  Result.Log:= TPath.Combine(Result.Dir, 'drag-lint\usage.log');
end;

/// <summary>The runner's Log-Lines: the non-empty lines of the log, none when it does not exist.</summary>
function LogLines(const pLog: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pLog) then
    Exit;
  for var L: string in TFile.ReadAllLines(pLog) do
    if L <> '' then
      Result:= Result + [L];
end;

/// <summary>One reader-verb call against a fresh LOCALAPPDATA: true when exactly one line with the wanted verb was appended.</summary>
function AppendsOne(pFx: TC4Fx; const pName, pVerb: string; const pArgs: array of string; out pDetail: string): Boolean;
begin
  var Loc: TLocal:= FreshLocal(pFx, pName);
  TT3.Go(pFx, pArgs);
  var Ln: TArray<string>:= LogLines(Loc.Log);
  pDetail:= string.Join(' | ', Ln);
  Result:= (Length(Ln) = 1) and (Ln[0].Split([#9])[1] = pVerb);
end;

procedure TDLT4ds2GainVerbTest.SetupFixture;  // dl:ok cyclomatic-complexity@22c7 -- REVIEWED 2026-12-06 DTEST4D: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2gain');
  var SavedLocal: string:= GetEnvironmentVariable('LOCALAPPDATA');
  try
    SetEnvironmentVariable('DRAGLINT_USAGE_LOG', nil);
    Fx.Put('src\uW.pas', UNIT_W);
    Fx.Put('src\uUse.pas', UNIT_USE);
    var Db: string:= Fx.P('gain.sqlite');
    FreshLocal(Fx, 'la0');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add(ID_V, TFile.Exists(Db), Db);
    var UwSize: Int64:= TFile.GetSize(Fx.P('src\uW.pas'));

    // T1: context appends exactly one line
    var Loc: TLocal:= FreshLocal(Fx, 'la1');
    var Ctx: TDLProcResult:= TT3.Go(Fx, ['context', '--task', CTX_TASK, '--db', Db]);
    var CtxExit: Integer:= Ctx.ExitCode;
    var Ln: TArray<string>:= LogLines(Loc.Log);
    var Joined: string:= string.Join(' | ', Ln);
    FRec.Add(ID_T1, Length(Ln) = 1, 'lines=' + IntToStr(Length(Ln)) + ' log=' + Loc.Log);
    var F: TArray<string>:= (if Length(Ln) >= 1 then Ln[0].Split([#9]) else nil);
    var Six: Boolean:= Length(F) = 6;  // dl:ok magic-literal@f9ad -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_T1A, Six and C4Rx(F[0], '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$'), Joined);
    FRec.Add(ID_T1B, Six and (F[1] = 'context') and (F[2] = 'gain'), Joined);
    FRec.Add(ID_T1C, Six and (StrToInt64Def(F[3], 0) > 0), Joined);
    FRec.Add(ID_T1D, Six and (StrToInt64Def(F[5], 0) >= UwSize), Joined + ' size=' + IntToStr(UwSize));
    FRec.Add(ID_T1E, Six and (StrToIntDef(F[4], 0) = 2), Joined);

    // T1f: the other reader hooks
    var Det: string;
    FRec.Add(ID_T1F_TEXT, AppendsOne(Fx, 'la_a', 'query', ['query', '--text', 'zzgainphrase', '--db', Db], Det), Det);
    FRec.Add(ID_T1F_NAME, AppendsOne(Fx, 'la_b', 'query', ['query', '--name', 'Save', '--db', Db], Det), Det);
    FRec.Add(ID_T1F_CALLERS, AppendsOne(Fx, 'la_c', 'find-callers', ['query', 'find-callers', '--name', 'Save', '--db', Db], Det), Det);

    // T2: gain --json over a hand-written log
    Loc:= FreshLocal(Fx, 'la2');
    TDirectory.CreateDirectory(ExtractFileDir(Loc.Log));
    TFile.WriteAllText(Loc.Log, HAND_LOG, TEncoding.ASCII);
    var G: TJSONValue:= TT4s2.Json(Fx, ['gain', '--json']);
    var GS: TJSONValue:= nil;
    try
      var Tot: TJSONValue:= (if G <> nil then G.FindValue('total') else nil);
      var TotTxt: string:= (if Tot <> nil then Tot.ToJSON else '');
      FRec.Add(ID_T2, (Tot <> nil) and (TT4s2.Fld(Tot, 'calls') = '3') and (TT4s2.Fld(Tot, 'tokens_returned') = '300') and
        (TT4s2.Fld(Tot, 'tokens_avoided') = '3000'), TotTxt);
      FRec.Add(ID_T2B, (Tot <> nil) and (Abs(StrToFloatDef(TT4s2.Fld(Tot, 'ratio'), 0, TFormatSettings.Invariant) - 10) < 0.01),  // dl:ok magic-literal@68a5 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
        'ratio=' + TT4s2.Fld(Tot, 'ratio'));
      var ByVerb: TJSONValue:= (if G <> nil then G.FindValue('by_verb') else nil);
      var CtxCount: Integer:= 0;
      var CtxRow: TJSONValue:= nil;
      if ByVerb is TJSONArray then
        for var V: TJSONValue in TJSONArray(ByVerb) do
          if TT4s2.Fld(V, 'verb') = 'context' then
          begin
            Inc(CtxCount);
            CtxRow:= V;
          end;
      FRec.Add(ID_T2C, (CtxCount = 1) and (TT4s2.Fld(CtxRow, 'calls') = '2') and (TT4s2.Fld(CtxRow, 'tokens_returned') = '250') and
        (TT4s2.Fld(CtxRow, 'tokens_avoided') = '2500'), (if ByVerb <> nil then ByVerb.ToJSON else ''));
      var ByDay: TJSONValue:= (if G <> nil then G.FindValue('by_day') else nil);
      FRec.Add(ID_T2D, (ByDay is TJSONArray) and (TJSONArray(ByDay).Count = 2) and (TT4s2.Fld(TJSONArray(ByDay).Items[0], 'day') = '2026-10-01') and
        (TT4s2.Fld(TJSONArray(ByDay).Items[0], 'calls') = '2') and (TT4s2.Fld(TJSONArray(ByDay).Items[1], 'calls') = '1'),
        (if ByDay <> nil then ByDay.ToJSON else ''));
      GS:= TT4s2.Json(Fx, ['gain', '--json', '--since', '2026-10-02']);
      var STot: TJSONValue:= (if GS <> nil then GS.FindValue('total') else nil);
      FRec.Add(ID_T2E, (STot <> nil) and (TT4s2.Fld(STot, 'calls') = '1') and (TT4s2.Fld(STot, 'tokens_returned') = '150'),
        (if STot <> nil then STot.ToJSON else ''));
    finally
      G.Free;
      GS.Free;
    end;
    var Txt: string:= TT3.Go(Fx, ['gain']).StdOut;
    FRec.Add(ID_T2F, C4Rx(Txt, 'TOTAL\s+3\s+300\s+3000\s'), Txt);

    // T3: DRAGLINT_USAGE_LOG=0 writes nothing
    Loc:= FreshLocal(Fx, 'la3');
    SetEnvironmentVariable('DRAGLINT_USAGE_LOG', '0');
    var Off: string;
    try
      Off:= TT3.Go(Fx, ['context', '--task', CTX_TASK, '--db', Db]).StdOut;
    finally
      SetEnvironmentVariable('DRAGLINT_USAGE_LOG', nil);
    end;
    FRec.Add(ID_T3, Length(LogLines(Loc.Log)) = 0, 'log exists: ' + BoolToStr(TFile.Exists(Loc.Log), True));
    FRec.Add(ID_T3B, Off.Contains('## Callers'), '');

    // T4: an unwritable LOCALAPPDATA does not change the verb
    var Bad: string:= Fx.P('la4');
    TDirectory.CreateDirectory(Bad);
    TFile.WriteAllText(TPath.Combine(Bad, 'drag-lint'), 'a file where the log directory should be', TEncoding.ASCII);
    SetEnvironmentVariable('LOCALAPPDATA', PChar(Bad));
    var Bo: TDLProcResult:= TT3.Go(Fx, ['context', '--task', CTX_TASK, '--db', Db]);
    FRec.Add(ID_T4, Bo.ExitCode = CtxExit, 'bad=' + IntToStr(Bo.ExitCode) + ' good=' + IntToStr(CtxExit));
    FRec.Add(ID_T4B, Bo.StdOut.Contains('## Callers'), '');

    // T5: a missing log is an all-zero report
    FreshLocal(Fx, 'la5');
    var Z: TDLProcResult:= TT3.Go(Fx, ['gain', '--json']);
    var ZJ: TJSONValue:= TJSONObject.ParseJSONValue(Z.StdOut);
    try
      FRec.Add(ID_T5, (ZJ <> nil) and (TT4s2.Fld(ZJ.FindValue('total'), 'calls') = '0') and (Z.ExitCode = 0), Z.StdOut);
    finally
      ZJ.Free;
    end;
  finally
    SetEnvironmentVariable('LOCALAPPDATA', PChar(SavedLocal));
    SetEnvironmentVariable('DRAGLINT_USAGE_LOG', nil);
    Fx.Free;
  end;
end;

procedure TDLT4ds2GainVerbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2GainVerbTest.T1GainCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GainCheck', [ID_V, ID_T1, ID_T1A, ID_T1B, ID_T1C, ID_T1D, ID_T1E, ID_T1F_TEXT, ID_T1F_NAME, ID_T1F_CALLERS,
    ID_T2, ID_T2B, ID_T2C, ID_T2D, ID_T2E, ID_T2F, ID_T3, ID_T3B, ID_T4, ID_T4B, ID_T5]);
  TDUnitX.RegisterTestFixture(TDLT4ds2GainVerbTest);

end.
