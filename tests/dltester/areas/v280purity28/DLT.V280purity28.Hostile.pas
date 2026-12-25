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

initialization
  TC4Registry.Add('V280purity28CallsCheck', PurityFixtureIds(FixtureOf(hsCalls)));
  TC4Registry.Add('V280purity28NamesCheck', PurityFixtureIds(FixtureOf(hsNames)));
  TC4Registry.Add('V280purity28FramesCheck', PurityFixtureIds(FixtureOf(hsFrames)));
  TC4Registry.Add('V280purity28NoLibraryCheck', PurityFixtureIds(FixtureOf(hsNoLibrary)));
  TC4Registry.Add('V280purity28LibraryCheck', PurityFixtureIds(FixtureOf(hsLibrary)));
  TDUnitX.RegisterTestFixture(TDLTV280purity28HostileTest);

end.
