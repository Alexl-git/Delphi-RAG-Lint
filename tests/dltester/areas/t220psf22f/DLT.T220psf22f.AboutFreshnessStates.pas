unit DLT.T220psf22f.AboutFreshnessStates;

/// <summary>Twin of run_about_freshness_states.ps1: the About window's index freshness tells current / resolve-owed / reparse-owed / index-newer apart (half A, the engine's `info --json` on an index aged by a scratch-DB write), and the plugin's VerdictLine keeps the verdicts on different severities with honest text (half B, a source-text scan with its own positive control).</summary>
/// <remarks>The fingerprint values hold semicolons inside string literals (TH2.Exec keeps them, see H2ExecSplit). One test per Check of the runner (same ids); the scenario runs once in SetupFixture. The ageing writes go through the FireDAC scratch-DB writer TH2.Exec (the runner used tests\DlSqlite.ps1). The engine is run through TT3.Go. Category t220psf22f.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_about_freshness_states.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psf22f')]
  TDLT220psf22fAboutFreshnessStatesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1AboutFreshnessStatesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4fs16.H2Common;

type
  /// <summary>One row of `info --json`: the verdict and the two stale flags.</summary>
  TFreshRow = record
    Found: Boolean;
    Verdict: string;
    ResolverStale: Boolean;
    IndexerStale: Boolean;
  end;

function IndexRow(pFx: TC4Fx; const pDb: string): TFreshRow;
begin
  Result:= Default(TFreshRow);
  var Text: string:= TT3.Go(pFx, ['info', '--json', '--db', pDb]).StdOut;
  var P: Integer:= Pos('{', Text);
  if P < 1 then
    Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Copy(Text, P, MaxInt));
  try
    var Idx: TJSONArray:= nil;
    if Root is TJSONObject then
      Idx:= TJSONObject(Root).GetValue('indexes') as TJSONArray;
    if (Idx = nil) or (Idx.Count = 0) then
      Exit;
    var O: TJSONObject:= Idx.Items[0] as TJSONObject;
    Result.Found:= True;
    Result.Verdict:= O.GetValue<string>('verdict', '');
    Result.ResolverStale:= O.GetValue<Boolean>('resolver_stale', False);
    Result.IndexerStale:= O.GetValue<Boolean>('indexer_stale', False);
  finally
    Root.Free;
  end;
end;

procedure Reindex(pFx: TC4Fx; const pProject, pDb: string);
begin
  TT3.Go(pFx, ['index', '--project', pProject, '--db', pDb]);
end;

/// <summary>The runner's CheckMapping: VerdictLine keeps the verdicts on their severities, with the honest wording.</summary>
function MappingOk(const pSrc: string; out pWhy: string): Boolean;
begin
  Result:= True;
  pWhy:= '';
  var M: TMatch:= TRegEx.Match(pSrc, 'function VerdictLine\(const AVerdict: string\): TDiagLine;(.*?)\r?\nend;', [roSingleLine]);
  if not M.Success then
  begin
    pWhy:= 'VerdictLine not found';
    Exit(False);
  end;
  var Body: string:= M.Groups[1].Value;
  var Rules: TArray<TArray<string>>:= [
    ['SameText\(AVerdict, ''current''\)[\s\S]{0,200}?dsOk', 'current is not dsOk'],
    ['SameText\(AVerdict, ''resolve-owed''\)[\s\S]{0,200}?dsWarn', 'resolve-owed is not dsWarn'],
    ['SameText\(AVerdict, ''reparse-owed''\)[\s\S]{0,200}?dsBad', 'reparse-owed is not dsBad'],
    ['AVerdict = ''''[\s\S]{0,200}?dsWarn', 'an ABSENT verdict is not dsWarn'],
    ['(?i)minutes', 'resolve-owed does not signal the CHEAP cost'],
    ['(?i)STALE', 'reparse-owed does not say answers are stale'],
    ['SameText\(AVerdict, ''index-newer''\)[\s\S]{0,300}?dsWarn', 'index-newer has no dsWarn case'],
    ['(?i)index-newer''\)[\s\S]{0,300}?newer engine', 'index-newer does not name the remedy (a newer engine)']];
  for var R: TArray<string> in Rules do
    if not TRegEx.IsMatch(Body, R[0]) then
    begin
      Result:= False;
      pWhy:= pWhy + R[1] + '; ';  // dl:ok concat-in-loop@127d -- test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant
    end;
end;

function CheckIds: TArray<string>;
begin
  Result:= [
    'CONTROL: an untouched index reports verdict=current',
    'a MISSING resolver stamp is resolve-owed, not current',
    'and it is flagged on the RESOLVER, not the indexer',
    'an index a whole extractor version behind is reparse-owed',
    'and it is flagged on the INDEXER',
    'an index resolved by a NEWER engine is index-newer',
    'CONTROL: the four states are four DISTINCT verdicts',
    'FIXTURE INTEGRITY: the ageing write actually took',
    'VerdictLine keeps the three verdicts on three severities, with honest text',
    'the two owed states are NOT collapsed to one severity',
    'POSITIVE CONTROL: mapping reparse-owed to dsOk makes half B FAIL'];
end;

procedure TDLT220psf22fAboutFreshnessStatesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t220psf22faf');
  try
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    TFile.WriteAllText(Fx.P('uA.pas'), 'unit uA;'#13#10'interface'#13#10'procedure Go;'#13#10'implementation'#13#10'procedure Go;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('App.dpr'), 'program App;'#13#10'uses'#13#10'  uA in ''uA.pas'';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
    var Db: string:= Fx.P('_D-RAG\App.sqlite');
    var Prj: string:= Fx.P('App.dpr');

    // ---- half A: the ENGINE decides freshness
    Reindex(Fx, Prj, Db);
    var Ok: TFreshRow:= IndexRow(Fx, Db);
    FRec.Add('CONTROL: an untouched index reports verdict=current', Ok.Found and (Ok.Verdict = 'current'), 'got ''' + Ok.Verdict + '''');

    TH2.Exec(Db, 'DELETE FROM schema_meta WHERE key=''resolver_fingerprint''');
    var Res: TFreshRow:= IndexRow(Fx, Db);
    FRec.Add('a MISSING resolver stamp is resolve-owed, not current', Res.Found and (Res.Verdict = 'resolve-owed'), 'got ''' + Res.Verdict + '''');
    FRec.Add('and it is flagged on the RESOLVER, not the indexer', Res.Found and Res.ResolverStale and not Res.IndexerStale);

    Reindex(Fx, Prj, Db);
    TH2.Exec(Db, 'UPDATE schema_meta SET value=''v=0.0.1-ancient;schema=21;pp=1;plat=win64'' WHERE key=''indexer_fingerprint''');
    var Rep: TFreshRow:= IndexRow(Fx, Db);
    FRec.Add('an index a whole extractor version behind is reparse-owed', Rep.Found and (Rep.Verdict = 'reparse-owed'), 'got ''' + Rep.Verdict + '''');
    FRec.Add('and it is flagged on the INDEXER', Rep.Found and Rep.IndexerStale);

    TH2.Exec(Db, 'UPDATE schema_meta SET value=''r=99.0.0-future;schema=1'' WHERE key=''resolver_fingerprint''');
    var NewR: TFreshRow:= IndexRow(Fx, Db);
    FRec.Add('an index resolved by a NEWER engine is index-newer', NewR.Found and (NewR.Verdict = 'index-newer'), 'got ''' + NewR.Verdict + '''');

    var Seen: TList<string>:= TList<string>.Create;
    try
      for var V: string in [Ok.Verdict, Res.Verdict, Rep.Verdict, NewR.Verdict] do
        if (V <> '') and not Seen.Contains(V) then
          Seen.Add(V);
      FRec.Add('CONTROL: the four states are four DISTINCT verdicts', Seen.Count = 4, 'distinct: ' + IntToStr(Seen.Count));
    finally
      Seen.Free;
    end;

    var Fp: string:= TT3.Go(Fx, ['sql', '--query', 'SELECT value FROM schema_meta WHERE key=''indexer_fingerprint''', '--db', Db, '--json']).StdOut;
    FRec.Add('FIXTURE INTEGRITY: the ageing write actually took', Fp.Contains('0.0.1-ancient'));

    // ---- half B: the PLUGIN maps the verdicts to severities
    var Diag: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Diagnose.pas'), TEncoding.ANSI);
    var Why: string;
    var Good: Boolean:= MappingOk(Diag, Why);
    FRec.Add('VerdictLine keeps the three verdicts on three severities, with honest text', Good, Why);
    FRec.Add('the two owed states are NOT collapsed to one severity',
      TRegEx.IsMatch(Diag, 'SameText\(AVerdict, ''resolve-owed''\)[\s\S]{0,200}?dsWarn') and TRegEx.IsMatch(Diag, 'SameText\(AVerdict, ''reparse-owed''\)[\s\S]{0,200}?dsBad'));
    var Broken: string:= TRegEx.Replace(Diag, '(SameText\(AVerdict, ''reparse-owed''\)[\s\S]{0,200}?)dsBad', '$1dsOk');
    var WhyB: string;
    FRec.Add('POSITIVE CONTROL: mapping reparse-owed to dsOk makes half B FAIL', (not MappingOk(Broken, WhyB)) and (Broken <> Diag),
      'the static check passed against a deliberately broken copy');
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psf22fAboutFreshnessStatesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psf22fAboutFreshnessStatesTest.T1AboutFreshnessStatesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1AboutFreshnessStatesCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT220psf22fAboutFreshnessStatesTest);

end.
