unit DLT.T2n1.Lintcli;

/// <summary>Twin of run_v159_LINTCLI.ps1: T1 a baseline fingerprint uses one canonical path (a baseline written by `lint &lt;relative&gt;` is honoured by `lint &lt;full path&gt;` and by lint-all and the other way round; a baseline an older engine wrote keeps matching), T2 `lint-all --changed-since &lt;rev&gt;` also narrows the review-marker-unused findings (scratch git repository).</summary>
/// <remarks>Same checks and expectations as the runner. The engine runs in-process (TDLEngine) in the scratch folder, stdout only; git runs as a child through TDLProcess. Scratch folder from TC4Fx (under no .git). Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v159_LINTCLI.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1LintcliTest = class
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
    procedure N3LintcliCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Engine,
  DLT.TwinKit;

const
  UnitText =
    'unit Invoices;'#10#10'interface'#10#10'function AddTax(pValue: Integer): Integer;'#10'procedure PrintAll;'#10#10'implementation'#10#10 +
    'function AddTax(pValue: Integer): Integer;'#10'begin'#10'  Result:= pValue * 119 div 100;'#10'end;'#10#10'procedure PrintAll;'#10'begin'#10'  try'#10 +
    '    WriteLn(AddTax(100));'#10'  except'#10'  end;'#10'end;'#10#10'end.'#10;
  StaleText = 'unit {0};'#10'interface'#10'procedure P{0};'#10'implementation'#10'procedure P{0};'#10'var X: Integer;'#10'begin'#10 +
    '  X:= 1; // dl:ok bare-except@dead -- REVIEWED 2026-11-29 nothing here to suppress'#10'  Inc(X);'#10'end;'#10'end.'#10;  // dl-hyg:ok fixture text, not a path

/// <summary>Runs the engine in a folder (stdout only, like 2&gt;$null).</summary>
function Eng(const pDir: string; const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, pDir);
end;

/// <summary>The findings array of an engine output (nil when it is not a JSON array); the caller frees it.</summary>
function Arr(const pText: string): TJSONArray;
begin
  Result:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  if J is TJSONArray then
    Result:= TJSONArray(J)
  else
    J.Free;
end;

/// <summary>The count a baseline run LEFT, or -1 when the run failed or its output is not a JSON array.</summary>
function LeftCount(const pRun: TDLRunResult): Integer;
begin
  var A: TJSONArray:= Arr(pRun.StdOut);
  try
    if A = nil then
      Exit(-1);
    if (A.Count = 0) and (pRun.ExitCode <> 0) then
      Exit(-1);
    Result:= A.Count;
  finally
    A.Free;
  end;
end;

/// <summary>Number of findings of a lint output.</summary>
function CountOf(const pRun: TDLRunResult): Integer;
begin
  var A: TJSONArray:= Arr(pRun.StdOut);
  try
    Result:= (if A = nil then 0 else A.Count);
  finally
    A.Free;
  end;
end;

/// <summary>The fingerprint an engine before 1.59 wrote: sha256 of rule|lowercase path as typed|trimmed line text (+ #0 ordinal).</summary>
function OldFingerprint(const pRule, pPath, pLineText: string; pOrdinal: Integer): string;
begin
  var Raw: string:= pRule.ToLowerInvariant + '|' + pPath.Replace('/', '\').ToLowerInvariant + '|' + pLineText;
  if pOrdinal > 0 then
    Raw:= Raw + #0 + IntToStr(pOrdinal);
  Result:= THashSHA2.GetHashString(Raw);
end;

/// <summary>The old-style baseline fingerprints of the findings of a run (and how many carry a relative path).</summary>
function OldFingerprints(const pRun: TDLRunResult; const pLines: TArray<string>; out pRelative: Integer): string;
begin
  Result:= '';
  pRelative:= 0;
  var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var A: TJSONArray:= Arr(pRun.StdOut);
  try
    if A = nil then
      Exit;
    for var V: TJSONValue in A do
    begin
      var Line: Integer:= C4Int(V, 'start_line');
      var Text: string:= (if Line >= 1 then pLines[Line - 1].Trim else '');
      var Key: string:= C4Str(V, 'rule').ToLowerInvariant + '|' + C4Str(V, 'file_path').ToLowerInvariant + '|' + Text;
      var K: Integer:= 0;
      if not Seen.TryGetValue(Key, K) then
        K:= 0;
      Seen.AddOrSetValue(Key, K + 1);
      Result:= Result + (if Result = '' then '' else ',') + '"' + OldFingerprint(C4Str(V, 'rule'), C4Str(V, 'file_path'), Text, K) + '"';
      if not TPath.IsPathRooted(C4Str(V, 'file_path')) then
        Inc(pRelative);
    end;
  finally
    A.Free;
    Seen.Free;
  end;
end;

/// <summary>Sorted comma list of the file names carrying a review-marker-unused finding.</summary>
function Unused(const pRun: TDLRunResult): string;
begin
  var L: TList<string>:= TList<string>.Create;
  var A: TJSONArray:= Arr(pRun.StdOut);
  try
    if A <> nil then
      for var V: TJSONValue in A do
        if C4Str(V, 'rule') = 'review-marker-unused' then
          L.Add(ExtractFileName(C4Str(V, 'file_path').Replace('/', '\')));
    L.Sort(TComparer<string>.Construct(
      function(const pL, pR: string): Integer
      begin
        Result:= CompareText(pL, pR);
      end));
    Result:= string.Join(',', L.ToArray);
  finally
    A.Free;
    L.Free;
  end;
end;

procedure TDLT2n1LintcliTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nlintcli');
  try
    // ---- T1 baseline path spelling
    var Dir: string:= Fx.P('bl');
    Fx.Put('bl\Invoices.pas', UnitText);
    var Db: string:= TPath.Combine(Dir, 'fix.sqlite');
    var Full: string:= TPath.Combine(Dir, 'Invoices.pas');
    FRec.Add('index', Eng(Dir, ['index', '.', '--db', Db]).ExitCode = 0);
    var LA: TArray<string>:= ['lint-all', '--db', Db, '--library-db', 'none', '--json'];
    var Ctl: Integer:= CountOf(Eng(Dir, ['lint', 'Invoices.pas', '--db', Db, '--json']));
    FRec.Add('CONTROL lint finds findings', Ctl >= 2, IntToStr(Ctl));
    var CtlAll: Integer:= CountOf(Eng(Dir, LA));
    FRec.Add('CONTROL lint-all finds findings', CtlAll >= Ctl, IntToStr(CtlAll));

    Eng(Dir, ['lint', 'Invoices.pas', '--db', Db, '--write-baseline', 'rel.json']);
    FRec.Add('relative baseline file written', TFile.Exists(TPath.Combine(Dir, 'rel.json')));
    var N: Integer:= LeftCount(Eng(Dir, ['lint', 'Invoices.pas', '--db', Db, '--baseline', 'rel.json', '--json']));
    FRec.Add('lint <rel> honours rel baseline (same spelling)', N = 0, 'left ' + IntToStr(N));
    N:= LeftCount(Eng(Dir, ['lint', Full, '--db', Db, '--baseline', 'rel.json', '--json']));
    FRec.Add('lint <full path> honours rel baseline', N = 0, 'left ' + IntToStr(N));
    N:= LeftCount(Eng(Dir, LA + ['--baseline', 'rel.json']));
    FRec.Add('lint-all honours rel baseline for the findings lint wrote', InRange(N, 0, CtlAll - Ctl), 'left ' + IntToStr(N) + ' of ' + IntToStr(CtlAll) + ' (lint wrote ' + IntToStr(Ctl) + ')');

    Eng(Dir, ['lint-all', '--db', Db, '--library-db', 'none', '--write-baseline', 'all.json']);
    N:= LeftCount(Eng(Dir, LA + ['--baseline', 'all.json']));
    FRec.Add('lint-all honours all baseline', N = 0, 'left ' + IntToStr(N));
    N:= LeftCount(Eng(Dir, ['lint', 'Invoices.pas', '--db', Db, '--baseline', 'all.json', '--json']));
    FRec.Add('lint <rel> honours lint-all baseline', N = 0, 'left ' + IntToStr(N));
    N:= LeftCount(Eng(Dir, ['lint', Full, '--db', Db, '--baseline', 'all.json', '--json']));
    FRec.Add('lint <full path> honours lint-all baseline', N = 0, 'left ' + IntToStr(N));

    // backward compatibility: a baseline an older engine wrote (absolute path as lint-all spelled it)
    var Lines: TArray<string>:= TFile.ReadAllLines(Full);
    var Rel: Integer;
    var Fps: string:= OldFingerprints(Eng(Dir, LA), Lines, Rel);
    TFile.WriteAllText(TPath.Combine(Dir, 'old.json'), '{"version":1,"fingerprints":[' + Fps + ']}', TEncoding.ASCII);
    N:= LeftCount(Eng(Dir, LA + ['--baseline', 'old.json']));
    FRec.Add('BACKCOMPAT old absolute-path baseline still matches in lint-all', (Fps <> '') and (N = 0), 'left ' + IntToStr(N));
    N:= LeftCount(Eng(Dir, ['lint', Full, '--db', Db, '--baseline', 'old.json', '--json']));
    FRec.Add('BACKCOMPAT old baseline matches lint <full path>', N = 0, 'left ' + IntToStr(N));
    // a 1.58 baseline written by `lint Invoices.pas --write-baseline` hashed the RELATIVE spelling
    var FpsRel: string:= OldFingerprints(Eng(Dir, ['lint', 'Invoices.pas', '--db', Db, '--json']), Lines, Rel);
    TFile.WriteAllText(TPath.Combine(Dir, 'oldrel.json'), '{"version":1,"fingerprints":[' + FpsRel + ']}', TEncoding.ASCII);
    N:= LeftCount(Eng(Dir, ['lint', 'Invoices.pas', '--db', Db, '--baseline', 'oldrel.json', '--json']));
    FRec.Add('BACKCOMPAT old RELATIVE-path baseline still matches lint <rel>', (Rel >= 1) and (N = 0), 'left ' + IntToStr(N) + ' relative=' + IntToStr(Rel));
    TFile.WriteAllText(TPath.Combine(Dir, 'none.json'), '{"version":1,"fingerprints":["0000"]}', TEncoding.ASCII);
    N:= LeftCount(Eng(Dir, ['lint', 'Invoices.pas', '--db', Db, '--baseline', 'none.json', '--json']));
    FRec.Add('CONTROL an unrelated baseline leaves all findings', N = Ctl, 'left ' + IntToStr(N) + ' want ' + IntToStr(Ctl));

    // ---- T2 --changed-since narrows review-marker-unused
    var Wc: string:= Fx.P('cs');
    Fx.Put('cs\OldUnit.pas', StaleText.Replace('{0}', 'OldUnit'));
    Fx.Put('cs\NewUnit.pas', 'unit NewUnit;'#10'interface'#10'procedure PNewUnit;'#10'implementation'#10'procedure PNewUnit;'#10'var X: Integer;'#10'begin'#10'  Inc(X);'#10'end;'#10'end.'#10);
    TTwinKit.Tool(Wc, 'git', ['init', '-q']);
    TTwinKit.Tool(Wc, 'git', ['config', 'user.name', 'lc']);
    TTwinKit.Tool(Wc, 'git', ['config', 'user.email', 'lc@example.invalid']);
    TTwinKit.Tool(Wc, 'git', ['config', 'core.autocrlf', 'false']);
    TTwinKit.Tool(Wc, 'git', ['config', 'commit.gpgsign', 'false']);
    TTwinKit.Tool(Wc, 'git', ['add', '--', '.']);
    TTwinKit.Tool(Wc, 'git', ['commit', '-q', '-m', 'base']);
    Fx.Put('cs\NewUnit.pas', StaleText.Replace('{0}', 'NewUnit'));
    var Db2: string:= TPath.Combine(Wc, 'db\cs.sqlite');
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Db2));
    FRec.Add('T2 index', Eng(Wc, ['index', Wc, '--db', Db2]).ExitCode = 0);
    var LA2: TArray<string>:= ['lint-all', '--db', Db2, '--library-db', 'none', '--json'];
    var All: string:= Unused(Eng(Wc, LA2));
    FRec.Add('CONTROL no flag: both stale markers reported', All = 'NewUnit.pas,OldUnit.pas', All);
    var Since: string:= Unused(Eng(Wc, LA2 + ['--changed-since', 'HEAD']));
    FRec.Add('since HEAD: only the marker on the changed line', Since = 'NewUnit.pas', Since);
  finally
    TTwinKit.Unlock(Fx.Work);
    Fx.Free;
  end;
end;

procedure TDLT2n1LintcliTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1LintcliTest.N3LintcliCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('N3LintcliCheck', ['index', 'CONTROL lint finds findings', 'CONTROL lint-all finds findings', 'relative baseline file written', 'lint <rel> honours rel baseline (same spelling)',
    'lint <full path> honours rel baseline', 'lint-all honours rel baseline for the findings lint wrote', 'lint-all honours all baseline', 'lint <rel> honours lint-all baseline',
    'lint <full path> honours lint-all baseline', 'BACKCOMPAT old absolute-path baseline still matches in lint-all', 'BACKCOMPAT old baseline matches lint <full path>',
    'BACKCOMPAT old RELATIVE-path baseline still matches lint <rel>', 'CONTROL an unrelated baseline leaves all findings', 'T2 index',
    'CONTROL no flag: both stale markers reported', 'since HEAD: only the marker on the changed line']);
  TDUnitX.RegisterTestFixture(TDLT2n1LintcliTest);

end.
