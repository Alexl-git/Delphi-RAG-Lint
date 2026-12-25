unit DLT.V270flowsmall27.Rules;

/// <summary>2.7 FLOWSMALL27: three gaps of the index bounds checker (index-possibly-out-of-range). (1) A guard whose
/// branch calls a routine that ends in Exit, or that may Exit before its raise, does not stop the caller: the access
/// after it is unguarded. (2) A for loop leaves its counter undefined: read as an index after the loop or on the next
/// pass of an enclosing loop, it needs a new value or a guard on both sides. (3) A field that several classes of one
/// unit declare has the type its own class (or an ancestor in the unit, or the unit) gives it.</summary>
/// <remarks>One fixture unit, indexed once. Fire = a finding, Ok = none; every shape has its opposite beside it. RED on
/// the base (88dfabd71): FireExit, FireMayExit, every FireNext* / FireAfter row, FireWrongList, FireSigned, OkOwnRange,
/// OkInherited, OkUnitVar. Category v270flowsmall27.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>FLOWSMALL27: findings and silences of index-possibly-out-of-range on one fixture unit.</summary>
  [TestFixture]  // dl:ok middle-man@c5ff -- REVIEWED 2026-12-24 RULETAILS27: each test only names the recorded check it reads
  [Category('v270flowsmall27')]
  TDLTV270flowsmall27RulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes and lints the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;  // dl:ok feature-envy@755c -- REVIEWED 2026-12-24 RULETAILS27: the set-up fills the fixture record of the area
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V270flowsmall27Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions;

const
  RULE_ID  = 'index-possibly-out-of-range';
  OUT_HEAD = 1500; { characters of an engine output shown in a failure message }
  CT_SHAPES: TArray<string> = [
    'FireExit', 'FireMayExit', 'OkRaise', 'FireNextWhile', 'FireNextCond', 'FireNextRepeat', 'FireNextContinue', 'FireNextBranch',
    'FireAfter', 'OkSetAfter', 'OkSetBefore', 'OkBothBranches', 'OkGuarded', 'OkBreak', 'OkOwnBody', 'OkOtherLoop', 'OkExitAfter',
    'FireWrongList', 'OkOwnList', 'OkOwnRange', 'FireWideRange', 'OkInherited', 'FireUnknownBase', 'OkUnitVar', 'FireSigned', 'OkUnsigned', 'OkNestedLocal', 'FireNestedLocal'];
  CT_USE = '''
    unit FxFlow;

    interface

    uses
      System.SysUtils, System.Classes, System.Generics.Collections, FxElse;

    type
      TSpan = class
      private
        Cnt: 0 .. 10;
        Part: TStringList;
        Off: Cardinal;
        S: array [1 .. 10] of Integer;
      public
        procedure OkOwnRange(i: Integer);
        procedure OkOwnList(Start: Integer);
        procedure OkUnsigned(const A: TArray<Integer>);
      end;

      TSpanChild = class(TSpan)
        procedure OkInherited(i: Integer);
      end;

      TFar = class(TElse)
        Q: array [1 .. 10] of Integer;
        procedure FireUnknownBase(i: Integer);
      end;

      TWide = class
      private
        Cnt: 0 .. 11;
        Part: TDictionary<Integer, string>;
        Off: Integer;
        W: array [1 .. 10] of Integer;
      public
        procedure FireWideRange(i: Integer);
        procedure FireWrongList(Start: Integer);
        procedure FireSigned(const A: TArray<Integer>);
      end;

      { the last declaration of each name in the unit }
      TLast = class
        Part: TStringList;
        Off: Cardinal;
        Lim: Integer;
      end;

    implementation

    var
      Lim: 0 .. 10;

    procedure Leave(const M: string);
    begin
      WriteLn(M);
      Exit;
    end;

    procedure MayExit(const M: string);
    begin
      if M = '' then Exit;
      raise Exception.Create(M);
    end;

    procedure Fail(const M: string);
    begin
      WriteLn(M);
      raise Exception.Create(M);
    end;

    procedure FireExit(const A: TArray<Integer>; i: Integer);
    var
      X: Integer;
    begin
      if (i < 0) or (i > High(A)) then Leave('range');
      X:= A[i];
      i:= 0;
    end;

    procedure FireMayExit(const A: TArray<Integer>; i: Integer);
    var
      X: Integer;
    begin
      if (i < 0) or (i > High(A)) then MayExit('range');
      X:= A[i];
      i:= 0;
    end;

    procedure OkRaise(const A: TArray<Integer>; i: Integer);
    var
      X: Integer;
    begin
      if (i < 0) or (i > High(A)) then Fail('range');
      X:= A[i];
      i:= 0;
    end;

    procedure FireNextWhile(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      while X < N do
      begin
        if i < Length(A) then X:= X + A[i];
        for i:= 0 to N do Inc(X);
      end;
    end;

    procedure FireNextCond(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      while (i < Length(A)) and (A[i] < N) do
        for i:= 0 to N do Inc(X);
    end;

    procedure FireNextRepeat(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      repeat
        if i <= High(A) then Inc(X, A[i]);
        for i:= 0 to High(A) do Inc(X);
      until X > N;
    end;

    procedure FireNextContinue(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      while X < N do
      begin
        if i < Length(A) then X:= X + A[i];
        for i:= 0 to N do Inc(X);
        if X = 7 then Continue;
        i:= 0;
      end;
    end;

    procedure FireNextBranch(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      while X < N do
      begin
        if i < Length(A) then X:= X + A[i];
        if N > 5 then
          for i:= 0 to N do Inc(X);
        if X = 7 then i:= 0;
      end;
    end;

    procedure FireAfter(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= i;
      for i:= 0 to N do Inc(X);
      if i < Length(A) then X:= A[i];
    end;

    procedure OkSetAfter(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      while X < N do
      begin
        if i < Length(A) then X:= X + A[i];
        for i:= 0 to N do Inc(X);
        i:= 0;
      end;
    end;

    procedure OkSetBefore(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      X:= 0;
      while X < N do
      begin
        i:= 0;
        if i < Length(A) then X:= X + A[i];
        for i:= 0 to N do Inc(X);
      end;
    end;

    procedure OkBothBranches(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      while X < N do
      begin
        if i < Length(A) then X:= X + A[i];
        for i:= 0 to N do Inc(X);
        if X > 9 then i:= 0 else i:= 1;
      end;
    end;

    procedure OkGuarded(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      while X < N do
      begin
        if (i >= 0) and (i < Length(A)) then X:= X + A[i];
        for i:= 0 to N do Inc(X);
      end;
    end;

    { the counter is defined after a Break }
    procedure OkBreak(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
      Found: Boolean;
    begin
      i:= 0;
      X:= i;
      Found:= False;
      for i:= 0 to High(A) do
        if A[i] = N then
        begin
          Found:= True;
          Break;
        end;
      if Found and (i < Length(A)) then X:= A[i];
    end;

    procedure OkOwnBody(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= i;
      while X < N do
        for i:= 0 to High(A) do Inc(X, A[i]);
    end;

    procedure OkOtherLoop(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= i;
      for i:= 0 to N do Inc(X);
      for i:= 0 to High(A) do Inc(X, A[i]);
    end;

    procedure OkExitAfter(const A: TArray<Integer>; N: Integer);
    var
      i, X: Integer;
    begin
      i:= 0;
      X:= 0;
      while i < Length(A) do
      begin
        if A[i] = N then
        begin
          for i:= 0 to N do Inc(X);
          Exit;
        end;
        Inc(i);
      end;
    end;

    procedure TSpan.OkOwnRange(i: Integer);
    var
      Top, X: Integer;
    begin
      Top:= 0;
      if i > 3 then Top:= Cnt else if i > 2 then Top:= Cnt - 1;
      while (i <= Top) and (i > 0) do
      begin
        X:= S[i];
        Dec(i);
      end;
    end;

    procedure TSpanChild.OkInherited(i: Integer);
    var
      Top, X: Integer;
    begin
      Top:= 0;
      if i > 3 then Top:= Cnt else if i > 2 then Top:= Cnt - 1;
      while (i <= Top) and (i > 0) do
      begin
        X:= S[i];
        Dec(i);
      end;
    end;

    { TElse is another unit's class: its Cnt is not known here }
    procedure TFar.FireUnknownBase(i: Integer);
    var
      Top, X: Integer;
    begin
      Top:= 0;
      if i > 3 then Top:= Cnt else if i > 2 then Top:= Cnt - 1;
      while (i <= Top) and (i > 0) do
      begin
        X:= Q[i];
        Dec(i);
      end;
    end;

    procedure TWide.FireWideRange(i: Integer);
    var
      Top, X: Integer;
    begin
      Top:= 0;
      if i > 3 then Top:= Cnt else if i > 2 then Top:= Cnt - 1;
      while (i <= Top) and (i > 0) do
      begin
        X:= W[i];
        Dec(i);
      end;
    end;

    procedure OkUnitVar(i: Integer);
    var
      Top, X: Integer;
      Z: array [1 .. 10] of Integer;
    begin
      Top:= 0;
      if i > 3 then Top:= Lim else if i > 2 then Top:= Lim - 1;
      while (i <= Top) and (i > 0) do
      begin
        X:= Z[i];
        Dec(i);
      end;
    end;

    procedure TSpan.OkOwnList(Start: Integer);
    var
      Flags: TArray<Boolean>;
      k: Integer;
    begin
      SetLength(Flags, Part.Count);
      k:= Start + 1;
      while (k < Part.Count) and (Part[k] = 'a') do
      begin
        Flags[k]:= True;
        Inc(k);
      end;
    end;

    { a dictionary: Part[k] says nothing about k }
    procedure TWide.FireWrongList(Start: Integer);
    var
      Flags: TArray<Boolean>;
      k: Integer;
    begin
      SetLength(Flags, Part.Count);
      k:= Start + 1;
      while (k < Part.Count) and (Part[k] = 'a') do
      begin
        Flags[k]:= True;
        Inc(k);
      end;
    end;

    procedure TSpan.OkUnsigned(const A: TArray<Integer>);
    var
      k, X: Integer;
    begin
      k:= Off;
      if k > High(A) then Exit;
      X:= A[k];
    end;

    procedure TWide.FireSigned(const A: TArray<Integer>);
    var
      k, X: Integer;
    begin
      k:= Off;
      if k > High(A) then Exit;
      X:= A[k];
    end;

    { a local of the enclosing routine, whatever a sibling routine or a class calls so }
    procedure OkNestedLocal(const A: TArray<Integer>);
    var
      Off: Cardinal;

      procedure Inner;
      var
        k, X: Integer;
      begin
        k:= Off;
        if k > High(A) then Exit;
        X:= A[k];
      end;

    begin
      Off:= 1;
      Inner;
    end;

    procedure FireNestedLocal(const A: TArray<Integer>);
    var
      Off: Integer;

      procedure Inner2;
      var
        k, X: Integer;
      begin
        k:= Off;
        if k > High(A) then Exit;
        X:= A[k];
      end;

    begin
      Off:= -1;
      Inner2;
    end;

    end.
    ''';
  CT_ELSE = '''
    unit FxElse;

    interface

    type
      TElse = class
        Cnt: Integer;
      end;

    implementation

    end.
    ''';

{ The outer routines of CT_USE that hold a finding, as ',A,B,'. }
function RoutinesHit(const pOut: string): string;  // dl:ok duplicate-code@14a5 -- REVIEWED 2026-12-24 RULETAILS27: fixture set-up of one test area; areas share no code but the common units
begin
  var Heads: TRegEx:= TRegEx.Create('^procedure (?:\w+\.)?(\w+)');
  var Names: TArray<string>:= nil;
  var Lines: TArray<string>:= string(CT_USE).Replace(#13, '').Split([#10]);
  for var M: TMatch in TRegEx.Matches(pOut, 'FxFlow\.pas:(\d+):\d+.*' + RULE_ID, [roIgnoreCase]) do
    for var I: Integer:= StrToInt(M.Groups[1].Value) - 1 downto 0 do
    begin
      var H: TMatch:= Heads.Match(Lines[I]);
      if not H.Success then Continue;
      if not MatchStr(H.Groups[1].Value, Names) then Names:= Names + [H.Groups[1].Value];
      Break;
    end;
  Result:= ',' + string.Join(',', Names) + ',';
end;

function CheckIds: TArray<string>;
begin
  Result:= ['index'];
  Result:= Result + CT_SHAPES;
end;

procedure TDLTV270flowsmall27RulesTest.SetupFixture;  // dl:ok duplicate-code@2838 -- REVIEWED 2026-12-24 RULETAILS27: fixture set-up of one test area; areas share no code but the common units
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v270flowsmall27');
  try
    Fx.Put('src\FxElse.pas', string(CT_ELSE));
    Fx.Put('src\FxFlow.pas', string(CT_USE));
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.P('a.sqlite')]);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + Copy(R.Out, 1, OUT_HEAD));
    R:= Fx.Run(['lint', Fx.P('src\FxFlow.pas'), '--db', Fx.P('a.sqlite'), '--rule', RULE_ID, '--no-budget']);
    var Hit: string:= RoutinesHit(R.Out);
    { no finding at all proves nothing: every Ok row fails then too }
    for var S: string in CT_SHAPES do
      FRec.Add(S, (Hit <> ',,') and (ContainsStr(Hit, ',' + S + ',') = StartsStr('Fire', S)), 'findings in ' + Hit + ' ' + Copy(R.Out, 1, OUT_HEAD));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV270flowsmall27RulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV270flowsmall27RulesTest.V270flowsmall27Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V270flowsmall27Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV270flowsmall27RulesTest);

end.
