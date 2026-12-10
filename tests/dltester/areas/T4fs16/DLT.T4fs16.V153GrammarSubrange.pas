unit DLT.T4fs16.V153GrammarSubrange;

/// <summary>Twin of run_v153_GRAMMAR_subrange.ps1 (grammar tree-sitter-delphi13 v1.4.15): a subrange bound is a constant EXPRESSION and the extractor reads the names of both bounds in every position -- P (no parse error), T (the declared type text is the WHOLE type, each bound name ONE `read` ref at its exact line:col), G (a subrange-typed global reads its bound), L (a classic local's set / subrange / array / string[N] type: bounds read, element + index types type_use) and N (no stray symbols: an inline record of a local adds only its member under the local, an enum type adds none).</summary>
/// <remarks>Twin of run_v153_GRAMMAR_subrange.ps1. Same 55 checks as the runner (1:1; the labels are the runner's printed labels, one per Sig / Refs call). Spawned CLI calls (index, sql --json) on a scratch fixture DB (the runner's DlSqlite reads become `sql --json`, positional rows). The runner and the twin walk ONE case table. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_GRAMMAR_subrange.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16V153GrammarSubrangeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16SubrangeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Fixture: array[0..57] of string = (
    'unit subr153;',
    '',
    'interface',
    '',
    'const',
    '  MAXCOLUMNCOUNT = 10;',
    '  CMul = 2; CLo = 1; CHi = 3; CShl = 1; CAnd = 7; COr = 8; CXor = 3; CMod = 5; CParen = 4; CNeg = 5;',
    '  CSetT = 4; CRecF = 5; CRecS = 6; CIx = 7; CEl = 8; CGlob = 9; CLoc = 8; CLocArr = 6; CLocStr = 12;',
    '  CInl = 3; CCase = 4;',
    '',
    'type',
    '  TEnumQ = (qA, qB, qC);',
    '  TElem  = class end;',
    '  TPlain = 1..10;                              //T1',
    '  TMul   = 1 .. CMul * 2;                      //T2',
    '  TLow   = CLo - 1 .. CHi + 1;                 //T3',
    '  TShl   = 0 .. 1 shl CShl;                    //T4',
    '  TAnd   = 0 .. CAnd and 15;                   //T5',
    '  TOr    = 0 .. COr or 1;                      //T6',
    '  TXor   = 0 .. CXor xor 1;                    //T7',
    '  TDivM  = CMod mod 2 .. (CParen - 1) * 2 + 1; //T8',
    '  TCall  = 0 .. High(Byte) - 1;                //T9',
    '  TSetT  = set of 1 .. CSetT * 2;              //T10',
    '  TNeg   = -CNeg .. CNeg;                      //T12',
    '  TNegL  = -10 .. -1;                          //T13',
    '  TChr   = ''a''..''z'';                           //T14',
    '  TChrN  = #65..#90;                           //T15',
    '  TQual  = TEnumQ.qA .. TEnumQ.qB;             //T16',
    '  TOne   = (N1);                               //N2',
    '  TRec = record',
    '    F: 0 .. CRecF * 2;                         //T11',
    '    S: set of 0 .. CRecS - 1;                  //T17',
    '  end;',
    '  TArr = array[0 .. CIx * 2] of 0 .. CEl + 1;  //T18',
    '',
    'var',
    '  G : 0..CGlob;                                //G1',
    '',
    'procedure P(V: Integer);',
    '',
    'implementation',
    '',
    'procedure P(V: Integer);',
    'var',
    '  Available: set of 1 .. MAXCOLUMNCOUNT * 2;   //L1',
    '  B: 0 .. CLoc * 2;                            //L2',
    '  A: array[0..CLocArr] of TElem;               //L3',
    '  X: array[TEnumQ] of TElem;                   //L4',
    '  S: string[CLocStr];                          //L5',
    '  R: record Inner: Integer; end;               //N1',
    'begin',
    '  var Z: array[0..CInl] of TElem;              //L7',
    '  case V of',
    '    CCase .. CCase * 2: B:= 1;                 //L8',
    '  end;',
    'end;',
    '',
    'end.');

  /// Case table, in the runner's order: S|id|name|want-type-text (Sig), R|id|name|kind (Refs), X = a fixed check.
  Cases: array[0..54] of string = (
    'X|P0 control: the fixture is indexed', 'X|P1 parse-errors=0',
    'S|T1|TPlain|1..10', 'S|T2|TMul|1 .. CMul * 2', 'R|T2|CMul|read',
    'S|T3|TLow|CLo - 1 .. CHi + 1', 'R|T3|CLo|read', 'R|T3|CHi|read',
    'S|T4|TShl|0 .. 1 shl CShl', 'R|T4|CShl|read', 'S|T5|TAnd|0 .. CAnd and 15', 'R|T5|CAnd|read',
    'S|T6|TOr|0 .. COr or 1', 'R|T6|COr|read', 'S|T7|TXor|0 .. CXor xor 1', 'R|T7|CXor|read',
    'S|T8|TDivM|CMod mod 2 .. (CParen - 1) * 2 + 1', 'R|T8|CMod|read', 'R|T8|CParen|read',
    'S|T9|TCall|0 .. High(Byte) - 1', 'R|T9|High|read', 'S|T10|TSetT|set of 1 .. CSetT * 2', 'R|T10|CSetT|read',
    'S|T11|F|0 .. CRecF * 2', 'R|T11|CRecF|read', 'S|T12|TNeg|-CNeg .. CNeg', 'R|T12|CNeg|read',
    'S|T13|TNegL|-10 .. -1', 'S|T14|TChr|''a''..''z''', 'S|T15|TChrN|#65..#90',
    'S|T16|TQual|TEnumQ.qA .. TEnumQ.qB', 'R|T16|TEnumQ|read', 'R|T16|qA|read', 'R|T16|qB|read',
    'S|T17|S|set of 0 .. CRecS - 1', 'R|T17|CRecS|read', 'S|T18|TArr|array[0 .. CIx * 2] of 0 .. CEl + 1', 'R|T18|CIx|read', 'R|T18|CEl|read',
    'X|T1/T13/T14/T15 a literal-only subrange emits no ref',
    'R|G1|CGlob|read', 'S|L1|Available|set of 1 .. MAXCOLUMNCOUNT * 2', 'R|L1|MAXCOLUMNCOUNT|read', 'S|L2|B|0 .. CLoc * 2', 'R|L2|CLoc|read',
    'R|L3|CLocArr|read', 'R|L3|TElem|type_use', 'R|L4|TEnumQ|type_use', 'R|L4|TElem|type_use', 'R|L5|CLocStr|read',
    'R|L7|CInl|read', 'R|L7|TElem|type_use', 'R|L8|CCase|read',
    'X|N1 an inline record of a local adds only its member, under the local (1.68 EXT168-PARSE2)', 'X|N2 (N1) is still an enumeration');

type
  TSym = record
    L: Integer;
    K, N, S, Q: string;
  end;

  TRef = record
    L, C: Integer;
    K, N: string;
  end;

function IdOf(const pCase: string): string;
begin
  var P: TArray<string>:= pCase.Split(['|']);
  if P[0] = 'X' then
    Exit(P[1]);
  Result:= P[1] + ' ' + P[2] + (if P[0] = 'S' then ' type text' else ' refs');
end;

function AllIds: TArray<string>;
begin
  Result:= nil;
  for var C: string in Cases do
    Result:= Result + [IdOf(C)];
end;

procedure TDLT4fs16V153GrammarSubrangeTest.SetupFixture;  // dl:ok cyclomatic-complexity@a3eb -- REVIEWED 2026-12-09 DTEST4F: one routine per runner check block, check for check; splitting would separate arms the runner keeps together
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-subrange');
  try
    var SB: TStringBuilder:= TStringBuilder.Create;
    try
      for var Ln: string in Fixture do
        SB.Append(Ln).Append(#10);
      Fx.Put('subr153.pas', SB.ToString);
    finally
      SB.Free;
    end;
    var Lines: TArray<string>;
    SetLength(Lines, Length(Fixture));
    for var K: Integer:= 0 to High(Fixture) do
      Lines[K]:= Fixture[K];
    var LineOf: TFunc<string, Integer>:= function(pId: string): Integer
      begin
        for var I: Integer:= 0 to High(Lines) do
          if TRegEx.IsMatch(Lines[I], '//' + pId + '$') then
            Exit(I + 1);
        raise EArgumentException.Create('no fixture line ' + pId);
      end;
    var Db: string:= TT4fDb.Guard(Fx.Db);
    var Done: string:= '';
    for var Ln: string in TT3.Go(Fx, ['index', Fx.Work, '--db', Db]).Both.Split([#10]) do
      if Ln.Trim.StartsWith('Done.') then
        Done:= Ln.Trim;
    var Syms: TArray<TSym>:= nil;
    var Refs: TArray<TRef>:= nil;
    var Q1: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT start_line, start_col, kind, name_text FROM refs');
    for var R: TArray<string> in Q1.Rows do
    begin
      var X: TRef;
      X.L:= StrToIntDef(R[0], -1);
      X.C:= StrToIntDef(R[1], -1);
      X.K:= R[2];
      X.N:= R[3];
      Refs:= Refs + [X];
    end;
    var Q2: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT start_line, kind, name, signature, qualified_name FROM symbols');
    for var R: TArray<string> in Q2.Rows do
    begin
      var S: TSym;
      S.L:= StrToIntDef(R[0], -1);
      S.K:= R[1];
      S.N:= R[2];
      S.S:= R[3];
      S.Q:= R[4];
      Syms:= Syms + [S];
    end;
    var MaxCount: Integer:= 0;
    for var S: TSym in Syms do
      if SameText(S.N, 'MAXCOLUMNCOUNT') then
        Inc(MaxCount);
    for var C: string in Cases do
    begin
      var P: TArray<string>:= C.Split(['|']);
      var Id: string:= IdOf(C);
      if P[0] = 'S' then
      begin
        var Got: TArray<string>:= nil;
        for var S: TSym in Syms do
          if (S.L = LineOf(P[1])) and SameText(S.N, P[2]) then
            Got:= Got + [S.S];
        FRec.Add(Id, (Length(Got) = 1) and (Got[0] = P[3]), 'got ''' + string.Join('|', Got) + '''');
      end
      else if P[0] = 'R' then
      begin
        var Ln: Integer:= LineOf(P[1]);
        var Text: string:= TRegEx.Replace(Lines[Ln - 1], '//.*$', '');
        var Want: string:= '';
        for var Mt: TMatch in TRegEx.Matches(Text, '\b' + P[2] + '\b') do
          Want:= Want + (if Want = '' then '' else ' ') + P[3] + '@' + IntToStr(Mt.Index);
        var Mine: TList<TRef>:= TList<TRef>.Create;
        try
          for var Rf: TRef in Refs do
            if (Rf.L = Ln) and SameText(Rf.N, P[2]) then
              Mine.Add(Rf);
          Mine.Sort(TComparer<TRef>.Construct(function(const A, B: TRef): Integer
            begin
              Result:= A.C - B.C;
            end));
          var Got: string:= '';
          for var Rf: TRef in Mine do
            Got:= Got + (if Got = '' then '' else ' ') + Rf.K + '@' + IntToStr(Rf.C);
          FRec.Add(Id, (Want <> '') and (Got = Want), 'want ''' + Want + ''' got ''' + Got + '''');
        finally
          Mine.Free;
        end;
      end
      else if Id = 'P0 control: the fixture is indexed' then
        FRec.Add(Id, MaxCount = 1, 'symbols=' + IntToStr(Length(Syms)))
      else if Id = 'P1 parse-errors=0' then
        FRec.Add(Id, TRegEx.IsMatch(Done, 'parse-errors=0\b'), Done)
      else if Id.StartsWith('T1/T13') then
      begin
        var Plain: Integer:= 0;
        for var Rf: TRef in Refs do
          if (Rf.L = LineOf('T1')) or (Rf.L = LineOf('T13')) or (Rf.L = LineOf('T14')) or (Rf.L = LineOf('T15')) then
            Inc(Plain);
        FRec.Add(Id, Plain = 0, 'refs=' + IntToStr(Plain));
      end
      else if Id.StartsWith('N1 ') then
      begin
        var N1: string:= '';
        var N1q: TArray<string>:= nil;
        for var S: TSym in Syms do
          if S.L = LineOf('N1') then
          begin
            N1:= N1 + (if N1 = '' then '' else ' ') + S.K + ':' + S.N;
            if SameText(S.K, 'field') then
              N1q:= N1q + [S.Q];
          end;
        FRec.Add(Id, (N1 = 'local_var:R field:Inner') and (Length(N1q) = 1) and N1q[0].ToLower.EndsWith('.r.inner'), 'got ''' + N1 + ''' q=''' + string.Join('|', N1q) + '''');
      end
      else
      begin
        var N2: string:= '';
        for var S: TSym in Syms do
          if S.L = LineOf('N2') then
            N2:= N2 + (if N2 = '' then '' else ' ') + S.K + ':' + S.N;
        FRec.Add(Id, N2 = 'enum:TOne enum_value:N1', 'got ''' + N2 + '''');
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16V153GrammarSubrangeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16V153GrammarSubrangeTest.T1S16SubrangeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16SubrangeCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs16V153GrammarSubrangeTest);

end.
