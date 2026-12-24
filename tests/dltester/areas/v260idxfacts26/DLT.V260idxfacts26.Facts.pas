unit DLT.V260idxfacts26.Facts;

/// <summary>2.6 IDXFACTS26 (owner ruling O-FP8, index guard tier 3): the indexer stores what a routine promises about
/// array indexes and sizes (symbol_facts.index_facts) and index-possibly-out-of-range reads it for a routine of another
/// unit. Silent now: an array another unit returns with a constant or a parameter's size, a guard whose branch calls a
/// routine that never returns, two arrays another unit sizes together, an index a range-checked list was read with
/// first, a lower side proven from every write (nested routines, by-reference arguments, functions of another unit), an
/// upper side from another unit's search function, a declared subrange, a field that only ever holds such values.</summary>
/// <remarks>Two fixture units, indexed once. Every Ok shape has a Fire control beside it that must stay a finding.
/// RED on the base: every Ok row except OkConv (already proven there when the other unit is indexed) and every fact_
/// row. A control row is only recorded when the engine produced findings at all. Category v260idxfacts26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>IDXFACTS26: the stored index facts and the findings they silence, with controls.</summary>
  [TestFixture]
  [Category('v260idxfacts26')]
  TDLTV260idxfacts26FactsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes and lints the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260idxfacts26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections;

const
  RULE_ID  = 'index-possibly-out-of-range';
  OUT_HEAD = 1500; { characters of an engine output shown in a failure message }
  CT_SHAPES: TArray<string> = [
    'OkCaptions', 'FireCaptions', 'OkLock', 'FireLock', 'OkRaise',
    'FireRaise', 'OkPair', 'FirePair', 'OkListed', 'FireListed',
    'OkNext', 'FireNext', 'OkFound', 'FireFound', 'OkConv',
    'FireConv', 'OkNested', 'FireNested', 'OkStep', 'FireStep',
    'OkOuterOut', 'FireOuterOut', 'OkSubrange', 'FireSubrange', 'OkFieldLim',
    'FireFieldLim', 'FireFieldUnset', 'FireSubrangeLow', 'FireForLeft', 'OkForAgain'];
  { routine, its stored text ('' : no row) }
  CT_FACTS: array[0..11] of array[0..1] of string = (
    ('Captions', 'size:r=n.8'),
    ('LockOf', 'size:r=cnt.0'),
    ('LockShort', ''),
    ('Fail', 'nr'),
    ('MaybeFail', ''),
    ('Two', 'pair:1|2'),
    ('TwoShort', ''),
    ('FindIdx', 'least:r=-1?;top:r=0'),
    ('Skip', 'least:r=0?0&skip/r/0/0'),
    ('NextPos', 'least:r=0?0&skip/r/-1/0'),
    ('PrevPos', ''),
    ('Element', 'idx:1=0'));
  CT_LIB = '''
    unit FxLib;

    interface

    uses
      System.SysUtils, System.Classes;

    const
      CONV: array[0..4] of Integer = (1, 2, 3, 4, 5);

    function Captions: TArray<string>;
    function LockOf(L: TStringList; const ANote: string): TArray<Boolean>;
    function LockShort(L: TStringList; const ANote: string): TArray<Boolean>;
    procedure Fail(const M: string);
    procedure MaybeFail(const M: string);
    procedure Two(n: Integer; out A, B: TArray<Integer>);
    procedure TwoShort(n: Integer; out A, B: TArray<Integer>);
    function FindIdx(const A: TArray<Integer>; V: Integer): Integer;
    function NextPos(P: Integer): Integer;
    function PrevPos(P: Integer): Integer;
    function Element(const A: TArray<Integer>; K: Integer): Integer;

    implementation

    function Captions: TArray<string>;
    begin
      Result:= ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
    end;

    function LockOf(L: TStringList; const ANote: string): TArray<Boolean>;
    var
      S: string;
      i: Integer;
    begin
      S:= ANote;
      SetLength(Result, L.Count);
      for i:= 0 to L.Count - 1 do Result[i]:= L[i] = S;
    end;

    function LockShort(L: TStringList; const ANote: string): TArray<Boolean>;
    var
      S: string;
    begin
      S:= ANote;
      if S = '' then Exit(nil);
      SetLength(Result, L.Count);
    end;

    procedure Fail(const M: string);
    begin
      if M = '' then raise Exception.Create('empty');
      raise Exception.Create(M);
    end;

    procedure MaybeFail(const M: string);
    begin
      if M <> '' then raise Exception.Create(M);
    end;

    procedure Two(n: Integer; out A, B: TArray<Integer>);
    begin
      SetLength(A, n * 2);
      SetLength(B, n * 2);
    end;

    procedure TwoShort(n: Integer; out A, B: TArray<Integer>);
    begin
      SetLength(A, n * 2);
      SetLength(B, n);
    end;

    function FindIdx(const A: TArray<Integer>; V: Integer): Integer;
    var
      i: Integer;
    begin
      Result:= -1;
      for i:= 0 to High(A) do
        if A[i] = V then Exit(i);
    end;

    function Skip(P: Integer): Integer;
    begin
      Result:= P;
      if P > 7 then Result:= Skip(P + 2);
    end;

    function NextPos(P: Integer): Integer;
    var
      J: Integer;
    begin
      J:= Skip(P);
      Result:= J + 1;
    end;

    function PrevPos(P: Integer): Integer;
    begin
      Result:= P;
      if P > 9 then Dec(Result);
    end;

    function Element(const A: TArray<Integer>; K: Integer): Integer;
    begin
      Result:= A[K];
    end;

    end.
    ''';
  CT_USE = '''
    unit FxUse;

    interface

    uses
      System.SysUtils, System.Classes, FxLib;

    type
      TSpan = record
        First, Last: Integer;
      end;

      THold = class
      private
        Cnt: 0 .. 10;
        Wide: 0 .. 11;
        LimA, LimB: Integer;
        S: array [1 .. 10] of Integer;
        Toks: TArray<Integer>;
        function StepOver(A: Integer): Integer;
        function StepBack(A: Integer): Integer;
      public
        function EndOf(A: Integer): Integer;
        procedure OkStep;
        procedure FireStep;
        procedure OkSubrange(i: Integer);
        procedure FireSubrange(i: Integer);
        procedure OkFieldLim(i: Integer);
        procedure FireFieldLim(i: Integer);
        procedure FireFieldUnset(i: Integer);
        procedure FireSubrangeLow;
      end;

    const
      BINS = 5;
      WIDTHS: array[0..7] of Integer = (1, 2, 3, 4, 5, 6, 7, 8);
      NARROW: array[0..6] of Integer = (1, 2, 3, 4, 5, 6, 7);

    implementation

    procedure OkCaptions;
    var
      C: TArray<string>;
      i, X: Integer;
    begin
      C:= Captions;
      for i:= 0 to High(C) do X:= WIDTHS[i];
    end;

    procedure FireCaptions;
    var
      C: TArray<string>;
      i, X: Integer;
    begin
      C:= Captions;
      for i:= 0 to High(C) do X:= NARROW[i];
    end;

    procedure OkLock(L: TStringList);
    var
      K: TArray<Boolean>;
      i: Integer;
      X: Boolean;
    begin
      K:= LockOf(L, 'a');
      for i:= 0 to L.Count - 1 do X:= K[i];
    end;

    procedure FireLock(L: TStringList);
    var
      K: TArray<Boolean>;
      i: Integer;
      X: Boolean;
    begin
      K:= LockShort(L, 'a');
      for i:= 0 to L.Count - 1 do X:= K[i];
    end;

    procedure OkRaise(const A: TArray<Integer>; i: Integer);
    var
      X: Integer;
    begin
      if (i < 0) or (i > High(A)) then Fail('range');
      X:= A[i];
      i:= 0;
    end;

    procedure FireRaise(const A: TArray<Integer>; i: Integer);
    var
      X: Integer;
    begin
      if (i < 0) or (i > High(A)) then MaybeFail('range');
      X:= A[i];
      i:= 0;
    end;

    procedure OkPair(n: Integer);
    var
      A, B: TArray<Integer>;
      i, X: Integer;
    begin
      Two(n, A, B);
      for i:= 0 to High(A) do X:= B[i];
    end;

    procedure FirePair(n: Integer);
    var
      A, B: TArray<Integer>;
      i, X: Integer;
    begin
      TwoShort(n, A, B);
      for i:= 0 to High(A) do X:= B[i];
    end;

    procedure OkListed(L: TStringList; Start: Integer);
    var
      Flags: TArray<Boolean>;
      k: Integer;
    begin
      SetLength(Flags, L.Count);
      k:= Start + 1;
      while (k < L.Count) and (L[k] = 'a') do
      begin
        Flags[k]:= True;
        Inc(k);
      end;
    end;

    procedure FireListed(L: TStringList; Start: Integer);
    var
      Flags: TArray<Boolean>;
      k: Integer;
    begin
      SetLength(Flags, L.Count);
      k:= Start + 1;
      while (k < L.Count) and (L[k] = 'a') do
      begin
        k:= k - 1;
        Flags[k]:= True;
        Inc(k, 2);
      end;
    end;

    procedure OkNext(const A: TArray<Integer>);
    var
      i, X: Integer;
    begin
      i:= 0;
      while i < Length(A) do
      begin
        X:= A[i];
        i:= NextPos(i);
      end;
    end;

    procedure FireNext(const A: TArray<Integer>);
    var
      i, X: Integer;
    begin
      i:= 0;
      while i < Length(A) do
      begin
        X:= A[i];
        i:= PrevPos(i);
      end;
    end;

    procedure OkFound(const A, B: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= High(A);
      if N > 3 then i:= FindIdx(A, 5);
      if i < 0 then Exit;
      X:= A[i];
    end;

    procedure FireFound(const A, B: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= High(B);
      if N > 3 then i:= FindIdx(A, 5);
      if i < 0 then Exit;
      X:= B[i];
    end;

    procedure OkConv(const AHist: array of Integer; ACase: Integer);
    const
      HIST_BINS = 9;
    var
      i, Last, X: Integer;
    begin
      if Length(AHist) < HIST_BINS then
        raise Exception.CreateFmt('needs %d bins', [HIST_BINS]);
      Last:= if ACase <= 3 then High(CONV) else HIST_BINS - 1;
      i:= 0;
      while (i < Last) and (AHist[i] = 0) do Inc(i);
      X:= if ACase <= 3 then 1 else i;
    end;

    procedure FireConv(const AHist: array of Integer; ACase: Integer);
    const
      HIST_BINS = 9;
    var
      i, Last, X: Integer;
    begin
      if Length(AHist) < HIST_BINS then
        raise Exception.CreateFmt('needs %d bins', [HIST_BINS]);
      Last:= if ACase <= 3 then High(CONV) else HIST_BINS + 2;
      i:= 0;
      while (i < Last) and (AHist[i] = 0) do Inc(i);
      X:= if ACase <= 3 then 1 else i;
    end;

    procedure OkNested(L: TStringList);
    var
      K: TArray<Boolean>;
      j, m: Integer;

      function IsHead(AIdx: Integer): Boolean;
      begin
        Result:= True;
        if (AIdx >= L.Count) or K[AIdx] then Exit(False);
      end;

      function Skipped(AFrom: Integer; out ALast: Integer): Boolean;
      begin
        ALast:= AFrom;
        if IsHead(AFrom + 1) then ALast:= AFrom + 1;
        Result:= ALast > AFrom;
      end;

    begin
      K:= LockOf(L, 'a');
      j:= 0;
      while j < L.Count do
      begin
        m:= j;
        if IsHead(j) and Skipped(j, m) then j:= m + 1 else Inc(j);
      end;
    end;

    procedure FireNested(L: TStringList);
    var
      K: TArray<Boolean>;
      j, m: Integer;

      function IsTail(AIdx: Integer): Boolean;
      begin
        Result:= True;
        if (AIdx >= L.Count) or K[AIdx] then Exit(False);
      end;

      function Backed(AFrom: Integer; out ALast: Integer): Boolean;
      begin
        ALast:= AFrom;
        if IsTail(AFrom - 1) then ALast:= AFrom - 1;
        Result:= ALast < AFrom;
      end;

    begin
      K:= LockOf(L, 'a');
      j:= 0;
      while j < L.Count do
      begin
        m:= j;
        if IsTail(j) and Backed(j, m) then j:= m + 1 else Inc(j);
      end;
    end;

    function THold.EndOf(A: Integer): Integer;
    var
      K: Integer;
    begin
      K:= A;
      while K < Length(Toks) do
      begin
        if Toks[K] = 3 then Exit(K);
        Inc(K);
      end;
      Result:= Length(Toks) - 1;
    end;

    function THold.StepOver(A: Integer): Integer;
    var
      R: TSpan;
    begin
      R:= Default(TSpan);
      R.Last:= -1;
      if Toks[0] = 2 then R.Last:= EndOf(A);
      Result:= R.Last + 1;
    end;

    function THold.StepBack(A: Integer): Integer;
    begin
      Result:= EndOf(A) - 1;
    end;

    procedure THold.OkStep;
    var
      I: Integer;
    begin
      I:= 0;
      while I < Length(Toks) do
        if Toks[I] = 1 then I:= StepOver(I) else Inc(I);
    end;

    procedure THold.FireStep;
    var
      I: Integer;
    begin
      I:= 0;
      while I < Length(Toks) do
        if Toks[I] = 1 then I:= StepBack(I) else Inc(I);
    end;

    procedure MarkLines(L: TStringList; out A, B: TArray<Boolean>);
    var
      i: Integer;
    begin
      SetLength(A, L.Count);
      SetLength(B, L.Count);
      for i:= 0 to L.Count - 1 do B[i]:= L[i] = '';
    end;

    procedure MarkFewer(L: TStringList; out A, B: TArray<Boolean>);
    var
      i: Integer;
    begin
      SetLength(A, L.Count);
      SetLength(B, L.Count - 1);
      for i:= 0 to L.Count - 2 do B[i]:= L[i] = '';
    end;

    procedure OkOuterOut(L: TStringList);
    var
      Arm, Els: TArray<Boolean>;
      j: Integer;

      function Marked(AIdx: Integer): Boolean;
      begin
        if (AIdx >= L.Count) or Els[AIdx] then Exit(False);
        Result:= True;
      end;

    begin
      MarkLines(L, Arm, Els);
      j:= 0;
      while j < L.Count do
      begin
        if Marked(j + 1) then Inc(j);
        Inc(j);
      end;
    end;

    procedure FireOuterOut(L: TStringList);
    var
      Arm, Els: TArray<Boolean>;
      j: Integer;

      function MarkedToo(AIdx: Integer): Boolean;
      begin
        if (AIdx >= L.Count) or Els[AIdx] then Exit(False);
        Result:= True;
      end;

    begin
      MarkFewer(L, Arm, Els);
      j:= 0;
      while j < L.Count do
      begin
        if MarkedToo(j + 1) then Inc(j);
        Inc(j);
      end;
    end;

    { the for loop leaves i undefined, and the next pass reads it }
    procedure FireForLeft(Lines: TStringList);
    var
      Anchors: TArray<Integer>;
      i, j, N, From: Integer;
    begin
      N:= 0;
      SetLength(Anchors, Lines.Count);
      i:= 0;
      while i < Lines.Count do
      begin
        if Anchors[i] = 0 then
        begin
          Inc(i);
          Continue;
        end;
        From:= i;
        j:= i + 1;
        while (j < Lines.Count) and (Anchors[j] > 0) do Inc(j);
        i:= j;
        for i:= From to j - 1 do Inc(N, Anchors[i]);
      end;
    end;

    { as above, but i is set again before it is read }
    procedure OkForAgain(Lines: TStringList);
    var
      Anchors: TArray<Integer>;
      i, j, N, From: Integer;
    begin
      N:= 0;
      SetLength(Anchors, Lines.Count);
      i:= 0;
      while i < Lines.Count do
      begin
        if Anchors[i] = 0 then
        begin
          Inc(i);
          Continue;
        end;
        From:= i;
        j:= i + 1;
        while (j < Lines.Count) and (Anchors[j] > 0) do Inc(j);
        for i:= From to j - 1 do Inc(N, Anchors[i]);
        i:= j;
      end;
    end;
    procedure THold.OkSubrange(i: Integer);
    var
      Lim, X: Integer;
    begin
      Lim:= 0;
      if i > 3 then Lim:= Cnt else if i > 2 then Lim:= Cnt - 1;
      while (i <= Lim) and (i > 0) do
      begin
        X:= S[i];
        Dec(i);
      end;
    end;

    procedure THold.FireSubrange(i: Integer);
    var
      Lim, X: Integer;
    begin
      Lim:= 0;
      if i > 3 then Lim:= Wide else if i > 2 then Lim:= Cnt - 1;
      while (i <= Lim) and (i > 0) do
      begin
        X:= S[i];
        Dec(i);
      end;
    end;

    procedure THold.OkFieldLim(i: Integer);
    var
      X: Integer;
    begin
      LimA:= Cnt;
      if S[1] = 0 then LimA:= Cnt - 1;
      while (i <= LimA) and (i > 0) do
      begin
        X:= S[i];
        Dec(i);
      end;
    end;

    procedure THold.FireFieldLim(i: Integer);
    var
      X: Integer;
    begin
      LimB:= Cnt;
      if S[1] = 0 then LimB:= Cnt + 1;
      while (i <= LimB) and (i > 0) do
      begin
        X:= S[i];
        Dec(i);
      end;
    end;

    procedure THold.FireFieldUnset(i: Integer);
    var
      X: Integer;
    begin
      while (i <= LimA) and (i > 0) do
      begin
        X:= S[i];
        Dec(i);
      end;
    end;

    procedure THold.FireSubrangeLow;
    var
      i, X: Integer;
    begin
      i:= Cnt;
      X:= S[i];
      Inc(i);
    end;

    end.
    ''';

{ The outer routines of CT_USE that hold a finding, as ',A,B,'. }
function RoutinesHit(const pOut: string): string;
begin
  var Heads: TRegEx:= TRegEx.Create('^procedure (?:\w+\.)?(\w+)');
  var Names: TArray<string>:= nil;
  var Lines: TArray<string>:= string(CT_USE).Replace(#13, '').Split([#10]);
  for var M: TMatch in TRegEx.Matches(pOut, 'FxUse\.pas:(\d+):\d+.*' + RULE_ID, [roIgnoreCase]) do
    for var I: Integer:= StrToInt(M.Groups[1].Value) - 1 downto 0 do
    begin
      var H: TMatch:= Heads.Match(Lines[I]);
      if not H.Success then Continue;
      if not MatchStr(H.Groups[1].Value, Names) then Names:= Names + [H.Groups[1].Value];
      Break;
    end;
  Result:= ',' + string.Join(',', Names) + ',';
end;

{ the name of each shape, 'fact_X' for a routine of the facts table }
function CheckIds: TArray<string>;
begin
  Result:= ['index'];
  for var S: string in CT_SHAPES do Result:= Result + [S];
  for var I: Integer:= Low(CT_FACTS) to High(CT_FACTS) do Result:= Result + ['fact_' + CT_FACTS[I][0]];
end;

procedure TDLTV260idxfacts26FactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260idxfacts26');
  try
    Fx.Put('src\FxLib.pas', string(CT_LIB));
    Fx.Put('src\FxUse.pas', string(CT_USE));
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.P('a.sqlite')]);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + Copy(R.Out, 1, OUT_HEAD));
    R:= Fx.Run(['lint', Fx.P('src\FxUse.pas'), '--db', Fx.P('a.sqlite'), '--rule', RULE_ID, '--no-budget']);
    var Hit: string:= RoutinesHit(R.Out);
    for var S: string in CT_SHAPES do
      FRec.Add(S, (Hit <> ',') and (ContainsStr(Hit, ',' + S + ',') = StartsStr('Fire', S)), 'findings in ' + Hit + ' ' + Copy(R.Out, 1, OUT_HEAD));
    R:= Fx.Run(['sql', '--db', Fx.P('a.sqlite'), '--query',
      'SELECT ''<'' || s.name || '' '' || COALESCE(f.index_facts, '''') || ''>'' AS row FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ORDER BY s.id']);
    for var I: Integer:= Low(CT_FACTS) to High(CT_FACTS) do
    begin
      var Found: Boolean:= ContainsStr(R.Out, '<' + CT_FACTS[I][0] + ' ' + CT_FACTS[I][1] + '>');
      FRec.Add('fact_' + CT_FACTS[I][0], Found, 'expected ' + CT_FACTS[I][1] + ' in ' + Copy(R.Out, 1, OUT_HEAD));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260idxfacts26FactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260idxfacts26FactsTest.V260idxfacts26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260idxfacts26Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV260idxfacts26FactsTest);

end.
