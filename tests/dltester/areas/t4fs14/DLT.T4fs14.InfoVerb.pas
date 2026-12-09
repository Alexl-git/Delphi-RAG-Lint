unit DLT.T4fs14.InfoVerb;

/// <summary>Twin of run_info_verb.ps1: `info --json` emits info/1 with the self-info fields (schema, name, version, license, build_date, tree_sitter block with the grammar DLL stamps - path, mtime, byte size, a real file - the ABI note, capabilities, exe_path, platform); the text form says MIT, labels the tree-sitter number an ABI version and prints the delphi13 DLL stamp; `info --db` is honoured in text mode (index line with the JSON verdict, no remedy line when none is owed, none without --db) and a planted older resolver stamp reads resolve-owed with the SAME remedy in text and JSON.</summary>
/// <remarks>Twin of run_info_verb.ps1. 34 checks, label for label (the DLL-stamp loop and the planted-stamp arm included; the arm is skipped exactly as the runner skips it when no sqlite3.dll sits beside the engine). Runs the hermetic engine copy (no machine drag-lint.json) like Get-HermeticEngine. The runner's C# sqlite P/Invoke is TT4.Exec. Labels with a machine path carry * for it. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_info_verb.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14InfoVerbTest = class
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
    procedure T1InfoVerbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1.Common,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

const
  MinVersionLen = 3;

type
  { The fields of one entry of the "indexes" array of `info --json --db ...`. }
  TIndexInfo = record
    Verdict: string;
    Remedy: string;
    Fingerprint: string;
  end;

{ A string field of a JSON object; '' when absent or null (PowerShell: $null). }
function Fld(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pO is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pO).GetValue(pKey);
    if (V <> nil) and (V is not TJSONNull) then Result:= V.Value;
  end;
end;

{ A sub-object of a JSON object; nil when absent or null. }
function Sub(pO: TJSONValue; const pKey: string): TJSONValue;
begin
  Result:= nil;
  if pO is TJSONObject then
  begin
    Result:= TJSONObject(pO).GetValue(pKey);
    if Result is TJSONNull then Result:= nil;
  end;
end;

{ A loaded-module stamp: present, not 'not loaded', not 'unknown'. }
function IsModule(const pV: string): Boolean;
begin
  Result:= (pV <> '') and not SameText(pV, 'not loaded') and not SameText(pV, 'unknown');
end;

{ JsonIdx of the runner: the indexes of `info --json` with one --db per path. }
function JsonIdx(pFx: TC4Fx; const pDbs: array of string): TArray<TIndexInfo>;
begin
  var Args: TArray<string>:= ['info', '--json'];
  for var D: string in pDbs do Args:= Args + ['--db', TT4fDb.Guard(D)];
  var J: string:= TT3.Go(pFx, Args, True).StdOut;
  Result:= nil;
  var I: Integer:= J.IndexOf('{');
  if I < 0 then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(J.Substring(I));
  try
    var Arr: TJSONValue:= Sub(V, 'indexes');
    if Arr is TJSONArray then
      for var E: TJSONValue in TJSONArray(Arr) do
      begin
        var R: TIndexInfo;
        R.Verdict:= Fld(E, 'verdict');
        R.Remedy:= Fld(E, 'remedy');
        R.Fingerprint:= Fld(E, 'resolver_fingerprint');
        Result:= Result + [R];
      end;
  finally
    V.Free;
  end;
end;

{ TextOut of the runner: the text form of `info` with one --db per path, stdout only, joined with LF. }
function TextOut(pFx: TC4Fx; const pDbs: array of string; out pExit: Integer): string;
begin
  var Args: TArray<string>:= ['info'];
  for var D: string in pDbs do Args:= Args + ['--db', TT4fDb.Guard(D)];
  var R: TDLProcResult:= TT3.Go(pFx, Args, True);
  pExit:= R.ExitCode;
  Result:= R.StdOut.Replace(#13#10, #10).TrimRight([#10]);
end;

procedure TDLT4fs14InfoVerbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-infoverb');
  var Owner: TJSONValue:= nil;
  try
    var Exit0: Integer;
    var Info: TDLProcResult:= TT3.Go(Fx, ['info', '--json'], True);
    Owner:= TJSONObject.ParseJSONValue(Info.StdOut);
    var TS: TJSONValue:= Sub(Owner, 'tree_sitter');
    FRec.Add('schema is info/1', SameText(Fld(Owner, 'schema'), 'info/1'));
    FRec.Add('name is drag-lint', SameText(Fld(Owner, 'name'), 'drag-lint'));
    FRec.Add('version present', Length(Fld(Owner, 'version')) >= MinVersionLen);
    FRec.Add('license is MIT', SameText(Fld(Owner, 'license'), 'MIT'));
    FRec.Add('build_date looks like a date', TRegEx.IsMatch(Fld(Owner, 'build_date'), '^\d{4}-\d{2}-\d{2}'));
    FRec.Add('tree_sitter block present', TS <> nil);

    // K20: the grammar DLL must be identifiable from `info` alone
    FRec.Add('tree_sitter.dll_delphi13 names a loaded module', IsModule(Fld(TS, 'dll_delphi13')));
    FRec.Add('tree_sitter.dll_dfm names a loaded module', IsModule(Fld(TS, 'dll_dfm')));
    for var K: string in ['dll_delphi13', 'dll_dfm'] do
    begin
      var V: string:= Fld(TS, K);
      FRec.Add('tree_sitter.' + K + ' carries an mtime', TRegEx.IsMatch(V, '\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}'));
      FRec.Add('tree_sitter.' + K + ' carries a byte size', TRegEx.IsMatch(V, '\s\d+ bytes$'));
      var P: string:= TRegEx.Split(V, '\s\s')[0];
      FRec.Add('tree_sitter.' + K + ' path resolves to a real file (*)', (P <> '') and TFile.Exists(P), P);
    end;
    FRec.Add('tree_sitter.abi_note says these numbers are ABI versions', TT14.Rx(Fld(TS, 'abi_note'), 'ABI'));
    FRec.Add('capabilities block present', Sub(Owner, 'capabilities') <> nil);
    var ExePath: string:= Fld(Owner, 'exe_path');
    FRec.Add('exe_path resolves to a real file', (ExePath <> '') and TFile.Exists(ExePath), ExePath);
    FRec.Add('platform is Win32|Win64', SameText(Fld(Owner, 'platform'), 'Win64') or SameText(Fld(Owner, 'platform'), 'Win32'));

    // text form (no --json) must also work and not error
    var Txt: string:= TextOut(Fx, [], Exit0);
    FRec.Add('info (text) exits 0', Exit0 = 0, 'exit=' + IntToStr(Exit0));
    FRec.Add('text form mentions MIT', TT14.Rx(Txt, 'MIT'));
    FRec.Add('text form labels the tree-sitter number as an ABI version', TT14.Rx(Txt, 'tree-sitter ABI:') and TT14.Rx(Txt, 'NOT a grammar version'));
    FRec.Add('text form prints the delphi13 DLL stamp', TT14.Rx(Txt, '(?m)^\s+delphi13 dll:.*\d{4}-\d{2}-\d{2}.*bytes'));

    // 1.20.4 T3: `info --db` is honoured in TEXT mode too
    Fx.Put('uA.pas', 'unit uA;'#10'interface'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'begin'#10'end;'#10'end.'#10);
    Fx.Put('App.dpr', 'program App;'#10'uses'#10'  uA in ''uA.pas'';'#10'begin'#10'end.'#10);
    var Db: string:= Fx.P('App.sqlite');
    var Missing: string:= Fx.P('NoSuch.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', TT4fDb.Guard(Db)], True);
    FRec.Add('FIXTURE: scratch index built with explicit --db', TFile.Exists(Db), Db);

    var JR: TArray<TIndexInfo>:= JsonIdx(Fx, [Db, Missing]);
    var T: string:= TextOut(Fx, [Db, Missing], Exit0);
    FRec.Add('info --db (text) exits 0', Exit0 = 0, 'exit=' + IntToStr(Exit0));
    var V0: string:= (if Length(JR) > 0 then JR[0].Verdict else '');
    var V1: string:= (if Length(JR) > 1 then JR[1].Verdict else '');
    FRec.Add('FIXTURE: JSON verdicts are current/missing (got ''current''/''missing'')', (Length(JR) = 2) and SameText(V0, 'current') and SameText(V1, 'missing'),
      'got ''' + V0 + '''/''' + V1 + '''');
    FRec.Add('text names the built index with the JSON verdict ''current''', TT14.Rx(T, '(?m)^index: ' + TRegEx.Escape(Db) + '  verdict: ' + TRegEx.Escape(V0) + '\s*$'));
    FRec.Add('text names the absent index with the JSON verdict ''missing''', TT14.Rx(T, '(?m)^index: ' + TRegEx.Escape(Missing) + '  verdict: ' + TRegEx.Escape(V1) + '\s*$'));
    FRec.Add('text prints no remedy line when no verdict owes one', not TT14.Rx(T, '(?m)^\s+remedy:'));
    FRec.Add('CONTROL: without --db the text form prints no index line', not TT14.Rx(TextOut(Fx, [], Exit0), '(?m)^index: '));

    // a verdict that OWES a remedy: plant an OLDER resolver stamp
    var SqliteDll: string:= TPath.Combine(ExtractFileDir(TT3.HermeticExe), 'sqlite3.dll');
    FRec.Add('FIXTURE: sqlite3.dll beside the engine (*)', TFile.Exists(SqliteDll), SqliteDll);
    if TFile.Exists(SqliteDll) then
    begin
      var Rfp: string:= (if Length(JR) > 0 then JR[0].Fingerprint else '');
      var Old: string:= TRegEx.Replace(Rfp, '^r=[^;]+;', 'r=0.0.1-alpha;');
      var Rc: Integer:= TT4.Exec(Db, 'UPDATE schema_meta SET value=''' + Old + ''' WHERE key=''resolver_fingerprint''');  // dl:ok sql-injection-concat@c647 -- REVIEWED 2026-12-09 DTEST4F: scratch fixture DB statement built from engine-reported values and literals of the twin, never user input (the engine sql verb is read-only, so the plant needs a hand SQLite writer)
      FRec.Add('FIXTURE: older resolver stamp planted (sqlite rc=0)', Rc = 0, 'sqlite rc=' + IntToStr(Rc));
      var JO: TArray<TIndexInfo>:= JsonIdx(Fx, [Db]);
      var TO_: string:= TextOut(Fx, [Db], Exit0);
      var OV: string:= (if Length(JO) > 0 then JO[0].Verdict else '');
      var OR_: string:= (if Length(JO) > 0 then JO[0].Remedy else '');
      FRec.Add('FIXTURE: planted older resolver stamp reads resolve-owed with a remedy (got ''resolve-owed'')',
        (Length(JO) = 1) and SameText(OV, 'resolve-owed') and (OR_ <> ''), 'got ''' + OV + '''');
      FRec.Add('text carries the resolve-owed verdict', TT14.Rx(TO_, '(?m)^index: ' + TRegEx.Escape(Db) + '  verdict: resolve-owed\s*$'));
      FRec.Add('text prints the SAME remedy the JSON form reports', TT14.Rx(TO_, '(?m)^\s+remedy: ' + TRegEx.Escape(OR_) + '\s*$'));
    end;
  finally
    Owner.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs14InfoVerbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14InfoVerbTest.T1InfoVerbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InfoVerbCheck', ['schema is info/1', 'name is drag-lint', 'version present', 'license is MIT', 'build_date looks like a date', 'tree_sitter block present',
    'tree_sitter.dll_delphi13 names a loaded module', 'tree_sitter.dll_dfm names a loaded module',
    'tree_sitter.dll_delphi13 carries an mtime', 'tree_sitter.dll_delphi13 carries a byte size', 'tree_sitter.dll_delphi13 path resolves to a real file (*)',
    'tree_sitter.dll_dfm carries an mtime', 'tree_sitter.dll_dfm carries a byte size', 'tree_sitter.dll_dfm path resolves to a real file (*)',
    'tree_sitter.abi_note says these numbers are ABI versions', 'capabilities block present', 'exe_path resolves to a real file', 'platform is Win32|Win64',
    'info (text) exits 0', 'text form mentions MIT', 'text form labels the tree-sitter number as an ABI version', 'text form prints the delphi13 DLL stamp',
    'FIXTURE: scratch index built with explicit --db', 'info --db (text) exits 0', 'FIXTURE: JSON verdicts are current/missing (got ''current''/''missing'')',
    'text names the built index with the JSON verdict ''current''', 'text names the absent index with the JSON verdict ''missing''',
    'text prints no remedy line when no verdict owes one', 'CONTROL: without --db the text form prints no index line', 'FIXTURE: sqlite3.dll beside the engine (*)',
    'FIXTURE: older resolver stamp planted (sqlite rc=0)', 'FIXTURE: planted older resolver stamp reads resolve-owed with a remedy (got ''resolve-owed'')',
    'text carries the resolve-owed verdict', 'text prints the SAME remedy the JSON form reports']);
  TDUnitX.RegisterTestFixture(TDLT4fs14InfoVerbTest);

end.
