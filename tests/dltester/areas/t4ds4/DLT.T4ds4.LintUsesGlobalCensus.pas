unit DLT.T4ds4.LintUsesGlobalCensus;

/// <summary>Twin of run_lint_uses_global_census.ps1: uses-global-census reports "N variable(s) and M const(s) from <unit>" at the uses entry (counts, names, declared totals), skips a form provider but not a datamodule, is acknowledged by `// dl:census-ok <unit>` (trailing, line above, any case) or `// dl:unit <unit> accepted` per unit name (multi-entry line), reports stale acknowledgements, ignores names declared in two units, is on by default and off by an explicit disabled entry.</summary>
/// <remarks>28 runner checks -> 28 tests, 1:1 (ids = the runner Check names). 22 fixture units / dfms as fixtures\cen_*.txt (extracted verbatim from the runner), indexed by a section manifest (index --all --config --only) in the scratch folder; three spawned lint-all runs (config enabled / disabled / empty), output = stdout + stderr. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_uses_global_census.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4LintUsesGlobalCensusTest = class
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
    procedure T1CensusCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..27] of string = (
    'POSITIVE: uReaderPos -> uProvider is reported once',
    'and it counts 2 variables and 1 const',
    'and it names all three drawn symbols',
    'and it is anchored at the uses line, not line 1',
    'the message states what the used unit DECLARES',
    'FORM provider -> SILENT',
    'DATAMODULE provider -> still reported',
    'and the datamodule edge names its DFM object count',
    'and it shows the ratio -- 1 var drawn of the 2 declared',
    '// dl:unit <unit> accepted -> suppressed',
    'POSITIVE CONTROL: the old dl:census-ok spelling still suppresses',
    'ZERO CENSUS: a reader that draws only a TYPE is silent',
    'TRAILING on the uses entry -> suppressed',
    'ON THE LINE ABOVE the entry -> suppressed',
    'CASE-INSENSITIVE unit match -> suppressed',
    'POSITIVE CONTROL: the unacknowledged reader still reports in the same run',
    'the acknowledged unit uP1 is suppressed',
    'and uP2 on the SAME line is still reported',
    'NOT IN USES: reported at the comment line',
    'and it says the unit is not in the uses clause',
    'and the real census finding still fires for that reader',
    'ZERO CENSUS: an ack on a unit nothing is drawn from is reported',
    'and it says nothing is drawn from it',
    'and that reader still reports its real uProvider census',
    'a name declared in two units is attributed to neither -> SILENT',
    'an explicit "disabled" entry reports nothing',
    'OFF BY DEFAULT since 2.12: an EMPTY config does not report the rule',
    'POSITIVE CONTROL: the off run still produced other findings');
  FIXTURES: array[0..21] of string = (
    'uProvider.pas', 'uReaderPos.pas', 'uReaderType.pas', 'uAckTrail.pas', 'uAckAbove.pas', 'uAckCase.pas', 'uP1.pas', 'uP2.pas', 'uMulti.pas',
    'uStaleNoUse.pas', 'uOther.pas', 'uFormProv.pas', 'uFormProv.dfm', 'uFormReader.pas', 'uDmProv.pas', 'uDmProv.dfm', 'uDmReader.pas',
    'uAckUnitWord.pas', 'uStaleZero.pas', 'uAmbigProv.pas', 'uAmbigThird.pas', 'uAmbigReader.pas');
  MANIFEST_JSON =
    '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
    '  "indexes": { "outDir": "out", "sections": [ { "name": "SecCensus", "db": "census.sqlite", "include": ["src"] } ] }'#10'}';

/// <summary>The runner's CensusIn / StaleIn: the census lines naming a reader file, split by the "dl:census-ok names" stale wording.</summary>
function Pick(const pLines: TArray<string>; const pReader: string; pStale: Boolean): TArray<string>;  // dl:ok boolean-flag-parameter@fab3 -- REVIEWED 2026-12-06 DTEST4D: mirrors the runner CensusIn / StaleIn pair (one scan, split by the stale wording); a flag keeps the 1:1 transcription
begin
  Result:= nil;
  for var L: string in pLines do
    if L.ToLower.Contains(pReader.ToLower) and (L.ToLower.Contains('dl:census-ok names') = pStale) then
      Result:= Result + [L];
end;

/// <summary>The lines joined by a blank, as PowerShell -join ' '.</summary>
function J(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' ', pLines);
end;

procedure TDLT4ds4LintUsesGlobalCensusTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4census');
  try
    for var N: string in FIXTURES do
      Fx.Put('src\' + N, TT4s4.FixText('cen_' + N + '.txt'));
    var CfgOn: string:= Fx.P('on.json');
    var CfgOff: string:= Fx.P('off.json');
    var CfgDef: string:= Fx.P('default.json');
    TFile.WriteAllText(CfgOn, '{ "enabled": [ "uses-global-census" ] }', TEncoding.ASCII);
    TFile.WriteAllText(CfgOff, '{ "disabled": [ "uses-global-census" ] }', TEncoding.ASCII);
    TFile.WriteAllText(CfgDef, '{ }', TEncoding.ASCII);
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    TFile.WriteAllText(Manifest, MANIFEST_JSON, TEncoding.ASCII);
    var Db: string:= Fx.P('out\census.sqlite');
    TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecCensus', '--jobs', '1']);
    var OnOut: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', CfgOn, '--quiet']).Both;
    var OffOut: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', CfgOff, '--quiet']).Both;
    TDLProcess.PlainDefaults:= True;  { a run without --enable }
    var DefOut: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', CfgDef, '--quiet']).Both;
    TDLProcess.PlainDefaults:= False;
    var Lines: TArray<string>:= nil;
    for var L: string in OnOut.Split([#10]) do
      if L.Contains('uses-global-census') then
        Lines:= Lines + [L.TrimRight([#13])];
    var Pos: TArray<string>:= Pick(Lines, 'uReaderPos.pas', False);
    FRec.Add(IDS[0], Length(Pos) = 1, 'got ' + IntToStr(Length(Pos)) + ' line(s) of ' + IntToStr(Length(Lines)) + ' total');
    FRec.Add(IDS[1], TT4s4.Rx(J(Pos), '2 variable\(s\) and 1 const\(s\)'), J(Pos));
    FRec.Add(IDS[2], TT4s4.Rx(J(Pos), 'gprovone') and TT4s4.Rx(J(Pos), 'gprovtwo') and TT4s4.Rx(J(Pos), 'cprovmax'), '');
    FRec.Add(IDS[3], TT4s4.Rx(J(Pos), 'uReaderPos\.pas:3:'), 'the uses entry IS the edge');
    FRec.Add(IDS[4], TT4s4.Rx(J(Pos), 'of the 2 and 1 that uProvider declares'), J(Pos));
    var FormEdge: TArray<string>:= Pick(Lines, 'uFormReader.pas', False);
    var DmEdge: TArray<string>:= Pick(Lines, 'uDmReader.pas', False);
    FRec.Add(IDS[5], Length(FormEdge) = 0, 'got ' + IntToStr(Length(FormEdge)));
    FRec.Add(IDS[6], Length(DmEdge) = 1, 'got ' + IntToStr(Length(DmEdge)));
    FRec.Add(IDS[7], TT4s4.Rx(J(DmEdge), 'plus 2 DFM object\(s\)'), J(DmEdge));
    FRec.Add(IDS[8], TT4s4.Rx(J(DmEdge), 'of the 2 and 0 that uDmProv declares'), J(DmEdge));
    FRec.Add(IDS[9], Length(Pick(Lines, 'uAckUnitWord.pas', False)) = 0, 'RED means the new spelling the MESSAGE advertises does not work');
    FRec.Add(IDS[10], Length(Pick(Lines, 'uAckTrail.pas', False)) = 0, '');
    FRec.Add(IDS[11], Length(Pick(Lines, 'uReaderType.pas', False)) = 0, 'no globals drawn means there is no coupling to report');
    FRec.Add(IDS[12], Length(Pick(Lines, 'uAckTrail.pas', False)) = 0, '');
    FRec.Add(IDS[13], Length(Pick(Lines, 'uAckAbove.pas', False)) = 0, '');
    FRec.Add(IDS[14], Length(Pick(Lines, 'uAckCase.pas', False)) = 0, '');
    FRec.Add(IDS[15], Length(Pos) = 1, 'without this, all three checks above pass with the rule switched off');
    var Multi: TArray<string>:= Pick(Lines, 'uMulti.pas', False);
    FRec.Add(IDS[16], not TT4s4.Rx(J(Multi), 'that uP1 declares'), 'RED means the marker is line-bound and took both edges with it');
    FRec.Add(IDS[17], TT4s4.Rx(J(Multi), 'that uP2 declares'), 'RED means the acknowledgement suppressed more than it named');
    var Sn: TArray<string>:= Pick(Lines, 'uStaleNoUse.pas', True);
    var Sz: TArray<string>:= Pick(Lines, 'uStaleZero.pas', True);
    FRec.Add(IDS[18], Length(Sn) = 1, 'got ' + IntToStr(Length(Sn)) + ' line(s)');
    FRec.Add(IDS[19], TT4s4.Rx(J(Sn), 'not in this unit'), '');
    FRec.Add(IDS[20], Length(Pick(Lines, 'uStaleNoUse.pas', False)) = 1, 'a stale ack acknowledges nothing, so it must not suppress');
    FRec.Add(IDS[21], Length(Sz) = 1, 'got ' + IntToStr(Length(Sz)) + ' line(s)');
    FRec.Add(IDS[22], TT4s4.Rx(J(Sz), 'draws no globals'), '');
    FRec.Add(IDS[23], Length(Pick(Lines, 'uStaleZero.pas', False)) = 1, '');
    FRec.Add(IDS[24], Length(Pick(Lines, 'uAmbigReader.pas', False)) = 0, 'the census under-counts rather than guessing');
    FRec.Add(IDS[25], not OffOut.Contains('uses-global-census'), '');
    FRec.Add(IDS[26], TRegEx.IsMatch(DefOut, ':\d+:\d+') and not DefOut.Contains('uses-global-census'), 'owner ruling 2026-12-28');
    FRec.Add(IDS[27], TRegEx.IsMatch(OffOut, ':\d+:\d+'), 'a silent run would pass the check above for the wrong reason');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4LintUsesGlobalCensusTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4LintUsesGlobalCensusTest.T1CensusCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CensusCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4LintUsesGlobalCensusTest);

end.
