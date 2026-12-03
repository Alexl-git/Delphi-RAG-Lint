unit DLT.D2b2.DocCrossdbMemberCallers;

/// <summary>A caller living only in an EXTRA store and reaching the target through a typed member access is documented (run_doc_crossdb_member_callers.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_crossdb_member_callers.ps1 (4 checks -> 4 tests). Category d2b2.
/// Two index sections (SecA: shared; SecB: shared + bside) are built with `index --all --config`; the
/// assertions read the APPLIED source blocks per declaration, with a non-empty-block requirement on both
/// positive controls (Decoy leaf-name collision; Lonely with no callers).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Cross-DB member-access callers.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocCrossdbMemberCallersTest = class
  strict private
    FWork: string;
    FDbsExist: Boolean;
    FDoIt: string;
    FLonely: string;
  public
    /// <summary>Stages the two-section fixture and applies both documents.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1. SANITY: both section DBs exist.</summary>
    [Test] procedure SanityBothDbsExist;
    /// <summary>2. cross-DB member-access caller user.Go is rendered.</summary>
    [Test] procedure MemberCallerRendered;
    /// <summary>3. POSITIVE CONTROL (a): Decoy is not attributed.</summary>
    [Test] procedure ControlDecoyNotAttributed;
    /// <summary>4. POSITIVE CONTROL (b): a symbol nothing calls gets no caller list.</summary>
    [Test] procedure ControlLonelyNoCallerList;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  THING = 'unit thing;'#10'interface'#10'type'#10'  TThing = class'#10'  public'#10'    procedure DoIt;'#10 +
    '    procedure Lonely;'#10'  end;'#10'implementation'#10'procedure Helper;'#10'begin'#10'end;'#10 +
    'procedure TThing.DoIt;'#10'begin'#10'end;'#10'procedure TThing.Lonely;'#10'begin'#10'  Helper;'#10'end;'#10'end.'#10;
  USER = 'unit user;'#10'interface'#10'procedure Go;'#10'implementation'#10'uses'#10'  thing;'#10'procedure Go;'#10 +
    'var'#10'  T: TThing;'#10'begin'#10'  T := TThing.Create;'#10'  T.DoIt;'#10'  T.Free;'#10'end;'#10'end.'#10;
  OTHER = 'unit other;'#10'interface'#10'type'#10'  TOther = class'#10'  public'#10'    procedure DoIt;'#10'  end;'#10 +
    'procedure Decoy;'#10'implementation'#10'procedure TOther.DoIt;'#10'begin'#10'end;'#10'procedure Decoy;'#10 +
    'var'#10'  O: TOther;'#10'begin'#10'  O := TOther.Create;'#10'  O.DoIt;'#10'  O.Free;'#10'end;'#10'end.'#10;
  CONFIG = '{'#13#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#13#10 +
    '  "indexes": {'#13#10'    "outDir": "out",'#13#10'    "sections": ['#13#10 +
    '      { "name": "SecA", "db": "a.sqlite", "include": ["shared"] },'#13#10 +
    '      { "name": "SecB", "db": "b.sqlite", "include": ["shared", "bside"] }'#13#10'    ]'#13#10'  }'#13#10'}'#13#10;

// The contiguous run of /// lines directly above the first line whose trimmed text equals a declaration.
function BlockAboveDecl(const pFile, pDecl: string): string;
begin
  var L: TArray<string>:= TD1.Lines(TD1.Get(pFile));
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(L) do
    if L[I].Trim = pDecl then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then
    Exit('<<declaration not found: ' + pDecl + '>>');
  Result:= '';
  var J: Integer:= Idx - 1;
  while (J >= 0) and L[J].Trim.StartsWith('///') do
  begin
    Result:= L[J] + (if Result = '' then '' else #10) + Result;
    Dec(J);
  end;
end;

procedure TDLD2b2DocCrossdbMemberCallersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b2crossdb');
  TDirectory.CreateDirectory(FWork + '\shared');
  TDirectory.CreateDirectory(FWork + '\bside');
  var ThingFile: string:= FWork + '\shared\thing.pas';
  TD1.Put(ThingFile, THING);
  TD1.Put(FWork + '\bside\user.pas', USER);
  TD1.Put(FWork + '\bside\other.pas', OTHER);
  var Cfg: string:= FWork + '\manifest.drag-lint.json';
  TFile.WriteAllText(Cfg, CONFIG, TEncoding.ASCII);
  var DbA: string:= FWork + '\out\a.sqlite';
  var DbB: string:= FWork + '\out\b.sqlite';
  TD1.Spawn(['index', '--all', '--config', Cfg, '--only', 'SecA', '--jobs', '1'], FWork);
  TD1.Spawn(['index', '--all', '--config', Cfg, '--only', 'SecB', '--jobs', '1'], FWork);
  FDbsExist:= TFile.Exists(DbA) and TFile.Exists(DbB);
  TD1.Spawn(['document', '--qname', 'thing.TThing.DoIt', '--db', DbA, '--db', DbB, '--apply', '--no-backup'], FWork);
  // the first apply shifts line numbers: reindex before the second
  TD1.Spawn(['index', '--all', '--config', Cfg, '--only', 'SecA', '--jobs', '1'], FWork);
  TD1.Spawn(['index', '--all', '--config', Cfg, '--only', 'SecB', '--jobs', '1'], FWork);
  FDoIt:= BlockAboveDecl(ThingFile, 'procedure DoIt;');
  TD1.Spawn(['document', '--qname', 'thing.TThing.Lonely', '--db', DbA, '--db', DbB, '--apply', '--no-backup'], FWork);
  FLonely:= BlockAboveDecl(ThingFile, 'procedure Lonely;');
end;

procedure TDLD2b2DocCrossdbMemberCallersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocCrossdbMemberCallersTest.SanityBothDbsExist;
begin
  Assert.IsTrue(FDbsExist, 'a.sqlite / b.sqlite missing');
end;

procedure TDLD2b2DocCrossdbMemberCallersTest.MemberCallerRendered;
begin
  Assert.IsTrue(TD1.M(FDoIt, '(Called from|Used by)[^\r\n]*\bGo\b'),
    'the only caller of DoIt lives in the extra store and reaches it via T.DoIt: ' + FDoIt);
end;

procedure TDLD2b2DocCrossdbMemberCallersTest.ControlDecoyNotAttributed;
begin
  Assert.IsTrue((FDoIt.Trim <> '') and not TD1.M(FDoIt, '\bDecoy\b'),
    'NON-EMPTY block required: absence of Decoy in an absent block proves nothing: ' + FDoIt);
end;

procedure TDLD2b2DocCrossdbMemberCallersTest.ControlLonelyNoCallerList;
begin
  Assert.IsTrue((FLonely.Trim <> '') and not TD1.M(FLonely, '(Called from|Used by)'),
    'NON-EMPTY block required (Lonely calls Helper, so it has a Calls: fact): ' + FLonely);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocCrossdbMemberCallersTest);

end.
