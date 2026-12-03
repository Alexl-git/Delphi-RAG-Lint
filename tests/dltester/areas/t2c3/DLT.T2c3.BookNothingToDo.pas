unit DLT.T2c3.BookNothingToDo;

/// <summary>`convert-apply` with a rules book that has nothing to do: an empty / comment-only /
/// parse-failing book, a #migrate with no site, or a book with no #convert block each get their
/// own message (not the old "sibling .dfm / #convert rule" sentence); the #convert controls keep
/// the old refusals and a real #migrate still converts.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_book_nothing_to_do.ps1 (17 checks -> 17 tests,
/// same expectations; fixtures are written from text in the unit). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_book_nothing_to_do.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3BookNothingToDoTest = class
  strict private
    FWork: string;
    FDb: string;
    FR: TCARuns;
    FBefore: string;
    FAfter: string;
    procedure W(const pName, pText: string);
    procedure Go(const pKey, pUnit, pBook: string; const pExtra: array of string);
    function NotOld(const pKey: string): Boolean;
    procedure AssertNoRules(const pKey: string);
    procedure AssertParseError(const pKey: string);
  public
    /// <summary>Writes the fixtures, indexes them and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>E empty / MUse: exit 1 and "holds no rules".</summary>
    [Test] procedure E_Empty_MUse;
    /// <summary>E empty / MForm: exit 1 and "holds no rules".</summary>
    [Test] procedure E_Empty_MForm;
    /// <summary>E comments / MUse: exit 1 and "holds no rules".</summary>
    [Test] procedure E_Comments_MUse;
    /// <summary>E comments / MForm: exit 1 and "holds no rules".</summary>
    [Test] procedure E_Comments_MForm;
    /// <summary>P unitword: the parse error is named, not the .dfm.</summary>
    [Test] procedure P_Unitword;
    /// <summary>P unknown: the parse error is named, not the .dfm.</summary>
    [Test] procedure P_Unknown;
    /// <summary>P convbad: the parse error is named, not the .dfm.</summary>
    [Test] procedure P_Convbad;
    /// <summary>S: #migrate T to T, no site, no .dfm: "no #migrate line", the unit named.</summary>
    [Test] procedure S_MigrateNoSiteNoDfm;
    /// <summary>S: #migrate T to T, no site, with .dfm: "no #migrate line".</summary>
    [Test] procedure S_MigrateNoSiteDfm;
    /// <summary>S: identity #migrate: "no #migrate line".</summary>
    [Test] procedure S_IdentityMigrate;
    /// <summary>N: only #note and raw lines: "no #convert block".</summary>
    [Test] procedure N_NoConvertBlock;
    /// <summary>J: JSON single unit: ok false, refused false, the sentence in error.</summary>
    [Test] procedure J_SingleUnit;
    /// <summary>J: JSON batch: both units carry the sentence.</summary>
    [Test] procedure J_Batch;
    /// <summary>C1: control: #convert book, no .dfm: the old refusal.</summary>
    [Test] procedure C1_ConvertNoDfm;
    /// <summary>C2: control: #convert book, .dfm, no match: the old refusal.</summary>
    [Test] procedure C2_ConvertNoMatch;
    /// <summary>C3: control: #migrate with a site converts the bytes.</summary>
    [Test] procedure C3_MigrateConverts;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

function TDLT2c3BookNothingToDoTest.NotOld(const pKey: string): Boolean;
begin
  var O: string:= FR.Out(pKey);
  Result:= (not TCA.Rx(O, 'sibling \.dfm')) and (not TCA.Rx(O, '#convert rule'));
end;

procedure TDLT2c3BookNothingToDoTest.AssertNoRules(const pKey: string);
begin
  Assert.AreEqual(1, FR.Code(pKey), FR.Out(pKey));
  Assert.IsTrue(TCA.Rx(FR.Out(pKey), 'holds no rules') and NotOld(pKey), FR.Out(pKey));
end;

procedure TDLT2c3BookNothingToDoTest.AssertParseError(const pKey: string);
begin
  Assert.AreEqual(1, FR.Code(pKey), FR.Out(pKey));
  Assert.IsTrue(TCA.Rx(FR.Out(pKey), 'failed validation') and TCA.Rx(FR.Out(pKey), 'line 1:') and NotOld(pKey), FR.Out(pKey));
end;

procedure TDLT2c3BookNothingToDoTest.W(const pName, pText: string);
begin
  TCA.Write(TPath.Combine(FWork, pName), pText);
end;

procedure TDLT2c3BookNothingToDoTest.Go(const pKey, pUnit, pBook: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(FWork, pUnit + '.pas'), '--rules',
    TPath.Combine(FWork, pBook + '.rules'), '--db', FDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, FWork);
end;

procedure TDLT2c3BookNothingToDoTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-nothing');
  FR:= TCARuns.Create;
  W('MLib.pas', 'unit MLib;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TOldK = (okA, okB);'#10'  TNewK = (nkA, nkB);'#10 +
    '  TOldC = class(TComponent)'#10'  end;'#10'  TNewC = class(TComponent)'#10'  end;'#10'implementation'#10'end.'#10);
  W('MUse.pas', 'unit MUse;'#10'interface'#10'uses'#10'  MLib;'#10'var'#10'  V: TOldK;'#10'implementation'#10'end.'#10);
  W('MNoSite.pas', 'unit MNoSite;'#10'interface'#10'implementation'#10'end.'#10);
  W('MForm.pas', 'unit MForm;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TMForm = class(TComponent)'#10'  end;'#10 +
    'implementation'#10'{$R *.dfm}'#10'end.'#10);
  W('MForm.dfm', 'object MForm: TMForm'#10'end'#10);
  W('empty.rules', '');
  W('comments.rules', '// nothing here'#10#10);
  W('unitword.rules', 'Unit MLib'#10);
  W('unknown.rules', '#unit MLib'#10);
  W('convbad.rules', 'Unit MLib'#10'#convert MLib.TOldC -> MLib.TNewC'#10);
  W('tt.rules', '#migrate TOldK -> TNewK'#10);
  W('identity.rules', '#migrate TOldK -> TOldK'#10);
  W('note.rules', '#note a note'#10'TOldK -> TNewK'#10);
  W('conv.rules', '#convert MLib.TOldC -> MLib.TNewC'#10);
  FDb:= TPath.Combine(FWork, 'm.sqlite');
  TCA.Index(FWork, FDb, FWork);
  for var B: string in ['empty', 'comments'] do
    for var U: string in ['MUse', 'MForm'] do
      Go('E.' + B + '.' + U, U, B, []);
  for var B: string in ['unitword', 'unknown', 'convbad'] do
    Go('P.' + B, 'MUse', B, []);
  Go('S1', 'MNoSite', 'tt', []);
  Go('S2', 'MForm', 'tt', []);
  Go('S3', 'MUse', 'identity', []);
  Go('N', 'MUse', 'note', []);
  Go('J1', 'MUse', 'empty', ['--format', 'json']);
  FR.Run('J2', ['convert-apply', '--unit', TPath.Combine(FWork, 'MUse.pas'), '--unit', TPath.Combine(FWork, 'MForm.pas'),
    '--rules', TPath.Combine(FWork, 'empty.rules'), '--db', FDb, '--format', 'json'], FWork);
  Go('C1', 'MUse', 'conv', []);
  Go('C2', 'MForm', 'conv', []);
  FBefore:= TCA.Text(TPath.Combine(FWork, 'MUse.pas'));
  Go('C3', 'MUse', 'tt', ['--apply', '--no-backup']);
  FAfter:= TCA.Text(TPath.Combine(FWork, 'MUse.pas'));
end;

procedure TDLT2c3BookNothingToDoTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3BookNothingToDoTest.V_IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'm.sqlite exists');
end;

procedure TDLT2c3BookNothingToDoTest.E_Empty_MUse;
begin
  AssertNoRules('E.empty.MUse');
end;

procedure TDLT2c3BookNothingToDoTest.E_Empty_MForm;
begin
  AssertNoRules('E.empty.MForm');
end;

procedure TDLT2c3BookNothingToDoTest.E_Comments_MUse;
begin
  AssertNoRules('E.comments.MUse');
end;

procedure TDLT2c3BookNothingToDoTest.E_Comments_MForm;
begin
  AssertNoRules('E.comments.MForm');
end;

procedure TDLT2c3BookNothingToDoTest.P_Unitword;
begin
  AssertParseError('P.unitword');
end;

procedure TDLT2c3BookNothingToDoTest.P_Unknown;
begin
  AssertParseError('P.unknown');
end;

procedure TDLT2c3BookNothingToDoTest.P_Convbad;
begin
  AssertParseError('P.convbad');
end;

procedure TDLT2c3BookNothingToDoTest.S_MigrateNoSiteNoDfm;
begin
  Assert.AreEqual(1, FR.Code('S1'), FR.Out('S1'));
  Assert.IsTrue(TCA.Rx(FR.Out('S1'), 'no #migrate line') and TCA.Rx(FR.Out('S1'), 'MNoSite') and NotOld('S1'), FR.Out('S1'));
end;

procedure TDLT2c3BookNothingToDoTest.S_MigrateNoSiteDfm;
begin
  Assert.AreEqual(1, FR.Code('S2'), FR.Out('S2'));
  Assert.IsTrue(TCA.Rx(FR.Out('S2'), 'no #migrate line') and NotOld('S2'), FR.Out('S2'));
end;

procedure TDLT2c3BookNothingToDoTest.S_IdentityMigrate;
begin
  Assert.AreEqual(1, FR.Code('S3'), FR.Out('S3'));
  Assert.IsTrue(TCA.Rx(FR.Out('S3'), 'no #migrate line') and NotOld('S3'), FR.Out('S3'));
end;

procedure TDLT2c3BookNothingToDoTest.N_NoConvertBlock;
begin
  Assert.AreEqual(1, FR.Code('N'), FR.Out('N'));
  Assert.IsTrue(TCA.Rx(FR.Out('N'), 'no #convert block') and NotOld('N'), FR.Out('N'));
end;

procedure TDLT2c3BookNothingToDoTest.J_SingleUnit;
begin
  Assert.IsNotNull(FR.J('J1'), FR.Out('J1'));
  Assert.AreEqual('false', TCA.Str(FR.J('J1'), 'ok'), 'ok');
  Assert.AreEqual('false', TCA.Str(FR.J('J1'), 'refused'), 'refused');
  Assert.IsTrue(TCA.Rx(TCA.Str(FR.J('J1'), 'error'), 'holds no rules'), FR.Out('J1'));
end;

procedure TDLT2c3BookNothingToDoTest.J_Batch;
begin
  Assert.IsNotNull(FR.J('J2'), FR.Out('J2'));
  var N: Integer:= 0;
  for var E: string in TCA.Pluck(FR.J('J2'), 'units', 'error') do
    if TCA.Rx(E, 'holds no rules') then
      Inc(N);
  Assert.AreEqual(2, N, FR.Out('J2'));
end;

procedure TDLT2c3BookNothingToDoTest.C1_ConvertNoDfm;
begin
  Assert.AreEqual(1, FR.Code('C1'), FR.Out('C1'));
  Assert.IsTrue(TCA.Rx(FR.Out('C1'), 'sibling \.dfm not found') and TCA.Rx(FR.Out('C1'), 'every #convert rule'), FR.Out('C1'));
end;

procedure TDLT2c3BookNothingToDoTest.C2_ConvertNoMatch;
begin
  Assert.AreEqual(1, FR.Code('C2'), FR.Out('C2'));
  Assert.IsTrue(TCA.Rx(FR.Out('C2'), 'no convertible instances found'), FR.Out('C2'));
end;

procedure TDLT2c3BookNothingToDoTest.C3_MigrateConverts;
begin
  Assert.AreEqual(0, FR.Code('C3'), FR.Out('C3'));
  Assert.IsTrue(TCA.Rx(FBefore, 'V: TOldK;'), 'before');
  Assert.IsTrue(TCA.Rx(FAfter, 'V: TNewK;'), 'after');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3BookNothingToDoTest);

end.
