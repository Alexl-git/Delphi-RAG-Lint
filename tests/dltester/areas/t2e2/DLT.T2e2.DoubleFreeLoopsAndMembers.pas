unit DLT.T2e2.DoubleFreeLoopsAndMembers;

/// <summary>double-free does not fire on a member / element / for-in iterator / inline var freed per loop pass, and still fires on three genuine double frees (straight line, one object freed inside a loop, inline var freed twice).</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (7 Checks -> 7 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_double_free_loops_and_members.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fDoubleFreeLoopsAndMembersTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Pair.Value.Free is not a free of Pair.</summary>
    [Test] procedure MemberOfIteratorQuiet;
    /// <summary>Items[I].Free is not a free of Items.</summary>
    [Test] procedure ElementOfArrayQuiet;
    /// <summary>The for-in iterator is a new object each pass.</summary>
    [Test] procedure ForInIteratorQuiet;
    /// <summary>An inline var re-creates the object each pass.</summary>
    [Test] procedure InlineVarInLoopQuiet;
    /// <summary>Free; Free; still fires.</summary>
    [Test] procedure GenuineStraightLineFires;
    /// <summary>One object freed inside a loop still fires.</summary>
    [Test] procedure GenuineInLoopFires;
    /// <summary>An inline-declared var freed twice still fires.</summary>
    [Test] procedure GenuineInlineDoubleFires;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function RowsIn(const pHits: TList<Integer>; const pNames: TArray<string>; const pRows: TArray<Integer>; const pProc: string): string;
begin
  Result:= '';
  for var H: Integer in pHits do
    begin
      var Best: string:= '(none)';
      for var I: Integer:= 0 to High(pNames) do
        if H >= pRows[I] then
          Best:= pNames[I];
      if Best = pProc then
        Result:= Result + IntToStr(H) + ',';
    end;
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.SetupFixture;
var
  Names: TArray<string>;
  Rows: TArray<Integer>;
  Hits: TList<Integer>;
  Lines: TArray<string>;
  Pas: string;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('dblfree');
  Pas:= TPath.Combine(FWork, 'uDoubleFreeLoops.pas');
  TT2e.Put(Pas, '''
    unit uDoubleFreeLoops;
    interface
    procedure MemberOfIterator(const F: string);
    procedure ElementOfArray(const F: string);
    procedure ForInIterator(const F: string);
    procedure InlineVarInLoop(const F: string);
    procedure GenuineStraightLine(const F: string);
    procedure GenuineInLoop(const F: string);
    procedure GenuineInlineDouble(const F: string);
    implementation
    uses System.SysUtils, System.Classes, System.Generics.Collections;
    { CAUSE A -- Pair.Value is a member of Pair, a different object every pass. }
    procedure MemberOfIterator(const F: string);
    var
      Map : TDictionary<string, TStringList>;
      Pair: TPair<string, TStringList>;
    begin
      Map := TDictionary<string, TStringList>.Create;
      Map.Add(F, TStringList.Create);
      for Pair in Map do Pair.Value.Free;
      Map.Free;
    end;
    { CAUSE A -- Items[I] is an element of Items, a different object every pass. }
    procedure ElementOfArray(const F: string);
    var
      Items: TArray<TStringList>;
      I    : Integer;
    begin
      SetLength(Items, 2);
      Items[0] := TStringList.Create;
      Items[1] := TStringList.Create;
      Items[0].Add(F);
      for I := 0 to High(Items) do Items[I].Free;
    end;
    { CAUSE B -- the for-in iterator is rebound at the top of every iteration. }
    procedure ForInIterator(const F: string);
    var
      List: TObjectList<TStringList>;
      L   : TStringList;
    begin
      List := TObjectList<TStringList>.Create(False);
      List.Add(TStringList.Create);
      List[0].Add(F);
      for L in List do L.Free;
      List.Free;
    end;
    { CAUSE C -- a fresh object per iteration, declared with an inline var. }
    procedure InlineVarInLoop(const F: string);
    begin
      for var I := 0 to 3 do
      begin
        var SB := TStringBuilder.Create;
        try
          SB.Append(F);
        finally
          SB.Free;
        end;
      end;
    end;
    { POSITIVE CONTROL 1 -- no loop anywhere. MUST fire. }
    procedure GenuineStraightLine(const F: string);
    var
      SB: TStringBuilder;
    begin
      SB := TStringBuilder.Create;
      SB.Append(F);
      SB.Free;
      SB.Free;
    end;
    { POSITIVE CONTROL 2 -- ONE object, created outside the loop, freed inside it. MUST fire. }
    procedure GenuineInLoop(const F: string);
    var
      SB: TStringBuilder;
      I : Integer;
    begin
      SB := TStringBuilder.Create;
      SB.Append(F);
      for I := 0 to 3 do
        SB.Free;
    end;
    { POSITIVE CONTROL 3 -- an inline-declared var freed twice. MUST fire. }
    procedure GenuineInlineDouble(const F: string);
    begin
      var SB := TStringBuilder.Create;
      SB.Append(F);
      SB.Free;
      SB.Free;
    end;
    end.
    ''');
  Names:= ['MemberOfIterator', 'ElementOfArray', 'ForInIterator', 'InlineVarInLoop', 'GenuineStraightLine', 'GenuineInLoop', 'GenuineInlineDouble'];
  Lines:= TFile.ReadAllLines(Pas);
  SetLength(Rows, Length(Names));
  for var N: Integer:= 0 to High(Names) do
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I] = 'procedure ' + Names[N] + '(const F: string);' then
        Rows[N]:= I + 1;
  Hits:= TList<Integer>.Create;
  try
    for var M: TMatch in TRegEx.Matches(TT2e.Eng(['lint', Pas]).Both, 'uDoubleFreeLoops\.pas:(\d+):\d+\s+\[\w+\]\s+double-free') do
      Hits.Add(StrToInt(M.Groups[1].Value));
    FO.Rec('MemberOfIteratorQuiet', RowsIn(Hits, Names, Rows, 'MemberOfIterator') = '', 'rows=' + RowsIn(Hits, Names, Rows, 'MemberOfIterator'));
    FO.Rec('ElementOfArrayQuiet', RowsIn(Hits, Names, Rows, 'ElementOfArray') = '', 'rows=' + RowsIn(Hits, Names, Rows, 'ElementOfArray'));
    FO.Rec('ForInIteratorQuiet', RowsIn(Hits, Names, Rows, 'ForInIterator') = '', 'rows=' + RowsIn(Hits, Names, Rows, 'ForInIterator'));
    FO.Rec('InlineVarInLoopQuiet', RowsIn(Hits, Names, Rows, 'InlineVarInLoop') = '', 'rows=' + RowsIn(Hits, Names, Rows, 'InlineVarInLoop'));
    FO.Rec('GenuineStraightLineFires', RowsIn(Hits, Names, Rows, 'GenuineStraightLine') <> '', 'no double-free in GenuineStraightLine');
    FO.Rec('GenuineInLoopFires', RowsIn(Hits, Names, Rows, 'GenuineInLoop') <> '', 'no double-free in GenuineInLoop');
    FO.Rec('GenuineInlineDoubleFires', RowsIn(Hits, Names, Rows, 'GenuineInlineDouble') <> '', 'no double-free in GenuineInlineDouble');
  finally
    Hits.Free;
  end;
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.MemberOfIteratorQuiet;
begin
  FO.Expect('MemberOfIteratorQuiet');
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.ElementOfArrayQuiet;
begin
  FO.Expect('ElementOfArrayQuiet');
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.ForInIteratorQuiet;
begin
  FO.Expect('ForInIteratorQuiet');
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.InlineVarInLoopQuiet;
begin
  FO.Expect('InlineVarInLoopQuiet');
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.GenuineStraightLineFires;
begin
  FO.Expect('GenuineStraightLineFires');
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.GenuineInLoopFires;
begin
  FO.Expect('GenuineInLoopFires');
end;

procedure TDLT2fDoubleFreeLoopsAndMembersTest.GenuineInlineDoubleFires;
begin
  FO.Expect('GenuineInlineDoubleFires');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fDoubleFreeLoopsAndMembersTest);

end.
