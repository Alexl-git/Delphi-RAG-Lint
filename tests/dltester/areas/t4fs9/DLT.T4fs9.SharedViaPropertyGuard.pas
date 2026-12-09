unit DLT.T4fs9.SharedViaPropertyGuard;

/// <summary>Twin of run_shared_via_property_guard.ps1 (wave 149 lane LX, 1.68 DTEST4F slice 9): 'Used in (via property X):' is an INBOUND fact on a dl:shared unit. The getter GetValue of TProvider serves two properties (Value, Twin); AUse (project A) reads P.Value, BUse (project B) reads P.Value and P.Twin. V1 A documents the via line naming AUse; V2 B's document KEEPS AUse (the merge) and gains BUse; V3 A adopts once (both entries tagged [A]AUse / [B]BUse, the Twin line kept); V4 neither project sees doc-drift and a further document run has no edit; C1 positive control: A stops reading P.Value, sees doc-drift, and its write reaps [A]AUse while [B]BUse stays; S1 no stray lint-report-date file in the caller cwd.</summary>
/// <remarks>Twin of run_shared_via_property_guard.ps1, check for check (13 labels, loop-free). Spawns the engine (index / document / lint-all) on a scratch fixture of three dirs (shared, a, b) with one DB per project under a\_D-RAG and b\_D-RAG; the engine's caller cwd is the scratch work folder, which S1 inspects exactly as the runner inspects its own cwd. No real DB. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shared_via_property_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9SharedViaPropertyGuardTest = class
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
    procedure T9ViaCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdFix = 'fixture indexed';
  IdV1 = 'V1 A wrote GetValue''s via line naming AUse';
  IdV2Keep = 'V2 the merged via line KEEPS the other project''s AUse';
  IdV2Gain = 'V2 the merged via line gains BUse';
  IdV3Tag = 'V3 adoption tags both: [A]AUse.UseIt and [B]BUse.UseIt';
  IdV3Twin = 'V3 the second via line (Twin, only B renders it) is kept by A''s write';
  IdV4DriftA = 'V4 A sees no doc-drift on MarkProv';
  IdV4DriftB = 'V4 B sees no doc-drift on MarkProv';
  IdV4IdemA = 'V4 idempotent under A';
  IdV4IdemB = 'V4 idempotent under B';
  IdC1Drift = 'C1 A sees doc-drift once its own use is gone';
  IdC1Reap = 'C1 A''s write reaps [A]AUse and keeps [B]BUse';
  IdS1 = 'S1 no stray lint-report-<date>.txt written into the caller cwd';
  ProvFmt = 'unit %s;%s'#10#10'interface'#10#10'type'#10'  TProvider = class'#10'  private'#10'    FValue: Integer;'#10'  public'#10'    function GetValue: Integer;'#10 +
    '    property Value: Integer read GetValue;'#10'    property Twin: Integer read GetValue;'#10'  end;'#10#10'implementation'#10#10'function TProvider.GetValue: Integer;'#10 +
    'begin'#10'  Result:= FValue;'#10'end;'#10#10'end.'#10;
  UserFmt = 'unit %s;'#10#10'interface'#10#10'uses MarkProv, PlainProv;'#10#10'function UseIt(const P: MarkProv.TProvider; const Q: PlainProv.TProvider): Integer;'#10#10 +
    'implementation'#10#10'function UseIt(const P: MarkProv.TProvider; const Q: PlainProv.TProvider): Integer;'#10'begin'#10'%s'#10'end;'#10#10'end.'#10;
  OwnRoots = '{ "ownRoots": [".", "../shared"] }';

type
  /// <summary>The runner's helper functions over one scratch fixture and its engine.</summary>
  TViaScript = class
  strict private
    FFx: TC4Fx;
    FWork: string;
  public
    /// <summary>Binds the helpers to a fixture.</summary>
    /// <param name="pFx">The scratch fixture (owned by the caller).</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>The runner's New-User: writes one using unit.</summary>
    /// <param name="pDir">a or b.</param>
    /// <param name="pUnit">AUse or BUse.</param>
    /// <param name="pBody">The function body line.</param>
    procedure NewUser(const pDir, pUnit, pBody: string);
    /// <summary>The runner's Reindex: one `index` per dir into the DB.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pDirs">The dirs.</param>
    procedure Reindex(const pDb: string; const pDirs: array of string);
    /// <summary>The runner's ReindexBoth: shared into both project DBs.</summary>
    procedure ReindexBoth;
    /// <summary>The runner's DocApply.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pUnit">MarkProv or PlainProv.</param>
    procedure DocApply(const pDb, pUnit: string);
    /// <summary>The runner's DocEditCount: edit(s) a dry `document` run reports; 0 for 'nothing to document'; -1 for an unknown shape.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pUnit">The shared unit.</param>
    /// <returns>The edit count.</returns>
    function DocEditCount(const pDb, pUnit: string): Integer;
    /// <summary>The runner's DriftCount: doc-drift / doc-engine-refresh lines naming the unit in a lint-all of the DB.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pUnit">The shared unit.</param>
    /// <returns>The line count.</returns>
    function DriftCount(const pDb, pUnit: string): Integer;
    /// <summary>The runner's ViaLine: the first 'Used in (via property X):' line of a shared unit, para tags stripped and trimmed.</summary>
    /// <param name="pUnit">The shared unit.</param>
    /// <param name="pProp">The property.</param>
    /// <returns>The line, or ''.</returns>
    function ViaLine(const pUnit, pProp: string): string;
    /// <summary>The A project DB.</summary>
    /// <returns>The path.</returns>
    function DbA: string;
    /// <summary>The B project DB.</summary>
    /// <returns>The path.</returns>
    function DbB: string;
  end;

constructor TViaScript.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FWork:= pFx.Work;
end;

function TViaScript.DbA: string;
begin
  Result:= TT4fDb.Guard(FFx.P('a\_D-RAG\A.sqlite'));
end;

function TViaScript.DbB: string;
begin
  Result:= TT4fDb.Guard(FFx.P('b\_D-RAG\B.sqlite'));
end;

procedure TViaScript.NewUser(const pDir, pUnit, pBody: string);
begin
  FFx.Put(pDir + '\' + pUnit + '.pas', Format(UserFmt, [pUnit, pBody]));
end;

procedure TViaScript.Reindex(const pDb: string; const pDirs: array of string);
begin
  for var D: string in pDirs do
    TDLProcess.Run(TT3.Exe, ['index', D, '--db', pDb], FWork);
end;

procedure TViaScript.ReindexBoth;
begin
  Reindex(DbA, [FFx.P('shared')]);
  Reindex(DbB, [FFx.P('shared')]);
end;

procedure TViaScript.DocApply(const pDb, pUnit: string);
begin
  TDLProcess.Run(TT3.Exe, ['document', '--unit', FFx.P('shared\' + pUnit + '.pas'), '--db', pDb, '--apply', '--no-backup'], FWork);
end;

function TViaScript.DocEditCount(const pDb, pUnit: string): Integer;
begin
  var O: string:= TRegEx.Replace(TDLProcess.Run(TT3.Exe, ['document', '--unit', FFx.P('shared\' + pUnit + '.pas'), '--db', pDb], FWork).StdOut, '</?para>', '');
  var M: TMatch:= TRegEx.Match(O, 'decl\(s\)[^,]*,\s*(\d+)\s*edit\(s\)');
  if M.Success then
    Exit(StrToIntDef(M.Groups[1].Value, -1));
  if ContainsText(O, 'nothing to document') then
    Exit(0);
  Result:= -1;  // an output shape this guard does not know is a FAIL, never a silent 0
end;

function TViaScript.DriftCount(const pDb, pUnit: string): Integer;
begin
  Result:= 0;
  var O: string:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', pDb, '--quiet', '--output', ExtractFilePath(pDb) + 'lint-report.txt'], FWork).StdOut;
  for var L: string in O.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, 'doc-drift|doc-engine-refresh') and C4Rx(L, '\\' + pUnit + '\.pas:') then
      Inc(Result);
end;

function TViaScript.ViaLine(const pUnit, pProp: string): string;
begin
  Result:= '';
  for var L: string in TFile.ReadAllText(FFx.P('shared\' + pUnit + '.pas'), TEncoding.ASCII).Replace(#13#10, #10).Split([#10]) do
    if ContainsText(L, 'Used in (via property ' + pProp + '):') then
      Exit(TRegEx.Replace(L, '</?para>', '').Trim);
end;

procedure TDLT4fs9SharedViaPropertyGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var RunStart: TDateTime:= Now;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-sharedvia');
  try
    var Cwd: string:= Fx.Work;
    var StrayReport: string:= TPath.Combine(Cwd, 'lint-report-' + FormatDateTime('yyyymmdd', Now) + '.txt');
    var Sc: TViaScript:= TViaScript.Create(Fx);
    try
      Fx.Put('shared\MarkProv.pas', Format(ProvFmt, ['MarkProv', '   // dl:shared ProjA, ProjB']));
      Fx.Put('shared\PlainProv.pas', Format(ProvFmt, ['PlainProv', '']));
      Sc.NewUser('a', 'AUse', '  Result:= P.Value + Q.Value;');
      Sc.NewUser('b', 'BUse', '  Result:= P.Value + P.Twin + Q.Value;');
      Fx.Put('a\_D-RAG\drag-lint-project.json', OwnRoots);
      Fx.Put('b\_D-RAG\drag-lint-project.json', OwnRoots);

      Sc.Reindex(Sc.DbA, [Fx.P('shared'), Fx.P('a')]);
      Sc.Reindex(Sc.DbB, [Fx.P('shared'), Fx.P('b')]);
      FRec.Add(IdFix, TFile.Exists(Sc.DbA) and TFile.Exists(Sc.DbB));

      Sc.DocApply(Sc.DbA, 'MarkProv');
      Sc.DocApply(Sc.DbA, 'PlainProv');
      Sc.ReindexBoth;
      var V1: string:= Sc.ViaLine('MarkProv', 'Value');
      FRec.Add(IdV1, C4Rx(V1, 'AUse\.UseIt'), 'line: ' + V1);

      Sc.DocApply(Sc.DbB, 'MarkProv');
      Sc.DocApply(Sc.DbB, 'PlainProv');
      Sc.ReindexBoth;
      var V2: string:= Sc.ViaLine('MarkProv', 'Value');
      FRec.Add(IdV2Keep, C4Rx(V2, 'AUse\.UseIt'), 'line: ' + V2);
      FRec.Add(IdV2Gain, C4Rx(V2, 'BUse\.UseIt'), 'line: ' + V2);

      Sc.DocApply(Sc.DbA, 'MarkProv');
      Sc.ReindexBoth;
      var V3: string:= Sc.ViaLine('MarkProv', 'Value');
      FRec.Add(IdV3Tag, C4Rx(V3, '\[A\]AUse\.UseIt') and C4Rx(V3, '\[B\]BUse\.UseIt'), 'line: ' + V3);
      var Tw: string:= Sc.ViaLine('MarkProv', 'Twin');
      FRec.Add(IdV3Twin, C4Rx(Tw, 'BUse\.UseIt'), 'line: ' + Tw);
      FRec.Add(IdV4DriftA, Sc.DriftCount(Sc.DbA, 'MarkProv') = 0);
      FRec.Add(IdV4DriftB, Sc.DriftCount(Sc.DbB, 'MarkProv') = 0);
      FRec.Add(IdV4IdemA, Sc.DocEditCount(Sc.DbA, 'MarkProv') = 0);
      FRec.Add(IdV4IdemB, Sc.DocEditCount(Sc.DbB, 'MarkProv') = 0);

      // C1: A stops reading P.Value -- its tagged entry is A's to reap, B's stays.
      Sc.NewUser('a', 'AUse', '  Result:= Q.Value;');
      Sc.Reindex(Sc.DbA, [Fx.P('a'), Fx.P('shared')]);
      FRec.Add(IdC1Drift, Sc.DriftCount(Sc.DbA, 'MarkProv') > 0);
      Sc.DocApply(Sc.DbA, 'MarkProv');
      Sc.ReindexBoth;
      var C1: string:= Sc.ViaLine('MarkProv', 'Value');
      FRec.Add(IdC1Reap, C4Rx(C1, '\[B\]BUse\.UseIt') and not C4Rx(C1, 'AUse'), 'line: ' + C1);

      FRec.Add(IdS1, not (TFile.Exists(StrayReport) and (TFile.GetLastWriteTime(StrayReport) >= RunStart)), StrayReport);
    finally
      Sc.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9SharedViaPropertyGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9SharedViaPropertyGuardTest.T9ViaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T9ViaCheck', [IdFix, IdV1, IdV2Keep, IdV2Gain, IdV3Tag, IdV3Twin, IdV4DriftA, IdV4DriftB, IdV4IdemA, IdV4IdemB, IdC1Drift, IdC1Reap, IdS1]);
  TDUnitX.RegisterTestFixture(TDLT4fs9SharedViaPropertyGuardTest);

end.
