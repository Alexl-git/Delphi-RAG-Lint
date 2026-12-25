unit DLT.V280purity28.Hostile;

/// <summary>2.8 PURITY28: a routine is stored as effect-free only when that is proved. The fixtures hold what must not be
/// called effect-free: a method with the name of a compiler intrinsic (<c>FItems.Insert</c>, a bare inherited
/// <c>Delete(0)</c>), a write to a variable of the enclosing routine, a raise, a class operator or a default property
/// that acts, a name nobody resolved. Controls: the real intrinsics on own locals, pure operators, getters and hosts
/// stay effect-free. The discarded-result rule follows.</summary>
/// <remarks>Category v280purity28; runner DLT.V260purityfileage26.PurityFixture. The last fixture runs without and with a
/// library index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The effect-free claim on hostile code, with controls.</summary>
  [TestFixture]
  [Category('v280purity28')]
  TDLTV280purity28HostileTest = class
  strict private
    FRecs: TArray<TC4Rec>;
  public
    /// <summary>Indexes the fixtures and reads the summaries once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Containers, properties, arguments, I/O, messages, callbacks, raise.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280purity28CallsCheck(const pId: string);
    /// <summary>Methods named like intrinsics, operators, overloads, casts.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280purity28NamesCheck(const pId: string);
    /// <summary>Nested routines, default properties, inherited methods, unresolved names.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280purity28FramesCheck(const pId: string);
    /// <summary>A library class, no library index.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280purity28NoLibraryCheck(const pId: string);
    /// <summary>The same with the library index.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280purity28LibraryCheck(const pId: string);
    /// <summary>An incremental index follows a class operator and a default property whose effect changed in another unit:
    /// no call edge names their users.</summary>
    [Test] procedure V280purity28IncrementalFollowsUnseenCallees;
  end;

implementation

uses
  System.SysUtils,
  DLT.V260purityfileage26.PurityFixture,
  DLT.V280purity28.Sources;

type
  { The fixtures in the order of FRecs. }
  THostileSet = (hsCalls, hsNames, hsFrames, hsNoLibrary, hsLibrary);

{ One 'not proven' row per name of pWrites, one 'proven' row per name of pFree. }
function Rows(const pWrites, pFree: TArray<string>): TArray<TArray<string>>;
begin
  Result:= nil;
  for var N: string in pWrites do Result:= Result + [['not_free_' + LowerCase(N), N, '-']];
  for var N: string in pFree do Result:= Result + [['effect_free_' + LowerCase(N), N, '+']];
end;

function FixtureOf(pSet: THostileSet): TPurityFixture;
const
  CDiscarded = 'discarded-effect-free-result';
begin
  Result:= Default(TPurityFixture);
  Result.Area:= 'v280purity28' + IntToStr(Ord(pSet));
  case pSet of
    hsCalls:
      begin
        Result.UnitName:= 'Hostile';
        Result.Source:= CT_CALLS;
        Result.Sums:= Rows(CT_CALLS_WRITE, CT_CALLS_FREE);
      end;
    hsNames:
      begin
        Result.UnitName:= 'Hostile2';
        Result.Source:= CT_NAMES;
        Result.Sums:= Rows(CT_NAMES_WRITE, CT_NAMES_FREE);
      end;
    hsFrames:
      begin
        Result.UnitName:= 'Hostile3';
        Result.Source:= CT_FRAMES;
        Result.Sums:= Rows(CT_FRAMES_WRITE, CT_FRAMES_FREE) + [
          ['outer_frame_array', 'WMark', '+o'],
          ['outer_frame_result', 'WSetRes', '+o'],
          ['outer_frame_length', 'WMarkLen', '+o'],
          ['outer_frame_field', 'WBump', '+o'],
          ['own_param_hides_outer', 'WOwnVar', '-o']];
      end;
  else
    Result.UnitName:= 'UsesMini';
    Result.Source:= CT_USES;
    Result.Sums:= Rows(CT_USES_WRITE, CT_USES_FREE);
    if pSet = hsLibrary then
    begin
      Result.LibSource:= CT_LIB;
      Result.Sums:= Result.Sums + [['effect_free_rlibpure', 'RLibPure', '+']];
    end;
  end;
  if pSet = hsFrames then
    Result.Cases:= [
      ['discarded_insert_silent', CDiscarded, '  UInsert;', '0'],
      ['discarded_pure_fires', CDiscarded, '  RFor([1]);', '1']];
end;

procedure TDLTV280purity28HostileTest.SetupFixture;
begin
  FRecs:= nil;
  for var S: THostileSet:= Low(THostileSet) to High(THostileSet) do
  begin
    FRecs:= FRecs + [TC4Rec.Create];
    RunPurityFixture(FRecs[Ord(S)], FixtureOf(S));
  end;
end;

procedure TDLTV280purity28HostileTest.TearDownFixture;
begin
  for var R: TC4Rec in FRecs do R.Free;
end;

procedure TDLTV280purity28HostileTest.V280purity28CallsCheck(const pId: string);
begin
  FRecs[Ord(hsCalls)].AssertCheck(pId);
end;

procedure TDLTV280purity28HostileTest.V280purity28NamesCheck(const pId: string);
begin
  FRecs[Ord(hsNames)].AssertCheck(pId);
end;

procedure TDLTV280purity28HostileTest.V280purity28FramesCheck(const pId: string);
begin
  FRecs[Ord(hsFrames)].AssertCheck(pId);
end;

procedure TDLTV280purity28HostileTest.V280purity28NoLibraryCheck(const pId: string);
begin
  FRecs[Ord(hsNoLibrary)].AssertCheck(pId);
end;

procedure TDLTV280purity28HostileTest.V280purity28LibraryCheck(const pId: string);
begin
  FRecs[Ord(hsLibrary)].AssertCheck(pId);
end;

procedure TDLTV280purity28HostileTest.V280purity28IncrementalFollowsUnseenCallees;
const
  CFillers = 12;
  CT_OPS = 'unit OpsU;'#10'interface'#10'type'#10'  TNum = record'#10'    V: Integer;'#10 +
    '    class operator Add(const A, B: TNum): TNum;'#10'  end;'#10'  TRow = class'#10'  private'#10'    FV: Integer;'#10 +
    '    function GetCell(I: Integer): Integer;'#10'  public'#10'    property Cells[I: Integer]: Integer read GetCell; default;'#10 +
    '  end;'#10'implementation'#10'var'#10'  GSeen: Integer;'#10'class operator TNum.Add(const A, B: TNum): TNum;'#10'begin'#10 +
    '  %s'#10'  Result.V:= A.V + B.V;'#10'end;'#10'function TRow.GetCell(I: Integer): Integer;'#10'begin'#10'  %s'#10 +
    '  Result:= FV + I;'#10'end;'#10'end.'#10;
  CT_USER = 'unit UserU;'#10'interface'#10'uses'#10'  OpsU;'#10'function SumOf(const A, B: TNum): TNum;'#10 +
    'function CellOf(ARow: TRow): Integer;'#10'function Plain(A: Integer): Integer;'#10'implementation'#10 +
    'function SumOf(const A, B: TNum): TNum;'#10'begin'#10'  Result:= A + B;'#10'end;'#10 +
    'function CellOf(ARow: TRow): Integer;'#10'begin'#10'  Result:= ARow[1];'#10'end;'#10 +
    'function Plain(A: Integer): Integer;'#10'begin'#10'  Result:= A + 1;'#10'end;'#10'end.'#10;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v280purity28i');
  try
    Fx.Put('src\UserU.pas', CT_USER);
    { without more units one changed file is too large a part for a scoped run }
    for var I: Integer:= 1 to CFillers do
      Fx.Put(Format('src\Fill%d.pas', [I]), Format('unit Fill%0:d;'#10'interface'#10'function F%0:d(A: Integer): Integer;'#10 +
        'implementation'#10'function F%0:d(A: Integer): Integer;'#10'begin'#10'  Result:= A + %0:d;'#10'end;'#10'end.'#10, [I]));
    var Db: string:= Fx.P('i.sqlite');
    var Free: TFunc<string>:= function: string
      begin
        Fx.Run(['index', Fx.P('src'), '--db', Db]);
        var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query', 'SELECT ''<'' || group_concat(s.name || ''='' || f.effect_free) || ''>'' AS r ' +
          'FROM (SELECT * FROM symbols ORDER BY name) s JOIN symbol_facts f ON s.id = f.symbol_id WHERE s.name IN (''CellOf'', ''Plain'', ''SumOf'')']);
        Result:= Copy(Q.Out, Pos('<', Q.Out), Pos('>', Q.Out) - Pos('<', Q.Out) + 1);
      end;
    Fx.Put('src\OpsU.pas', Format(CT_OPS, ['', '']));
    Assert.AreEqual('<CellOf=1,Plain=1,SumOf=1>', Free(), 'pure operator and getter');
    Fx.Put('src\OpsU.pas', Format(CT_OPS, ['Inc(GSeen);', 'Inc(GSeen);']));
    Assert.AreEqual('<CellOf=0,Plain=1,SumOf=0>', Free(), 'both act now');
    Fx.Put('src\OpsU.pas', Format(CT_OPS, ['', '']));
    Assert.AreEqual('<CellOf=1,Plain=1,SumOf=1>', Free(), 'pure again');
  finally
    Fx.Free;
  end;
end;

initialization
  TC4Registry.Add('V280purity28CallsCheck', PurityFixtureIds(FixtureOf(hsCalls)));
  TC4Registry.Add('V280purity28NamesCheck', PurityFixtureIds(FixtureOf(hsNames)));
  TC4Registry.Add('V280purity28FramesCheck', PurityFixtureIds(FixtureOf(hsFrames)));
  TC4Registry.Add('V280purity28NoLibraryCheck', PurityFixtureIds(FixtureOf(hsNoLibrary)));
  TC4Registry.Add('V280purity28LibraryCheck', PurityFixtureIds(FixtureOf(hsLibrary)));
  TDUnitX.RegisterTestFixture(TDLTV280purity28HostileTest);

end.
