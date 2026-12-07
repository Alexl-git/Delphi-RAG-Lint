unit DLT.T4ds2.GrammarDirwordRemainder;

/// <summary>Twin of run_grammar_dirword_remainder.ps1 (TSITTER-DIRWORD remainder, 1.40): directive and calling-convention words used as NAMES (record/class fields after a prior field, unit vars and consts, `var C: Integer library;`, routine locals, params, enum values, properties) parse and are indexed in every slot the ext-dirword lane left open. Asserted: zero parser-error / syntax-error findings over the nine-unit set and every name is a symbol; positive control: a broken twin (missing ':') raises a finding, and the first name of each list is found, so the symbol read works.</summary>
/// <remarks>22 runner checks -> 22 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (index with --library-db none --rule-cache-warm off, lint --rule, sql). Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_grammar_dirword_remainder.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2GrammarDirwordRemainderTest = class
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
    procedure T1DirwordCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T4ds2.Common;

type
  /// <summary>One unit of the set: interface text, implementation text, expected symbol names (the first is the control).</summary>
  TCase = record
    Name: string;
    Intf: string;
    Impl: string;
    Want: TArray<string>;
  end;

const
  ID_IDX_GOOD = 'index exits 0 (good)';
  ID_IDX_BAD = 'index exits 0 (bad)';
  ID_CONTROL = 'CONTROL broken twin raises parser-error/syntax-error';
  ID_ZERO = 'ASSERT zero parser-error/syntax-error over the directive-word set';
  REC_INTF = 'type'#10'  TR = record'#10'    A: Integer;'#10'    Stdcall: Integer;'#10'    Cdecl, Pascal: Integer;'#10'    Register: Integer;'#10 +
    '    Safecall: Integer;'#10'    Winapi: Integer;'#10'    Inline: Integer;'#10'  end;';
  PROC_R = 'procedure R(Platform, Message, Name, Index, Read, Write, Default: Integer);';

function Cases: TArray<TCase>;
  function C(const pName, pIntf, pImpl: string; const pWant: array of string): TCase;
  begin
    Result.Name:= pName;
    Result.Intf:= pIntf;
    Result.Impl:= pImpl;
    Result.Want:= nil;
    for var W: string in pWant do
      Result.Want:= Result.Want + [W];
  end;
begin
  Result:= [
    C('recCallconvLater', REC_INTF, '', ['A', 'Stdcall', 'Cdecl', 'Pascal', 'Register', 'Safecall', 'Winapi', 'Inline']),
    C('clsCallconvLater', 'type'#10'  TC = class'#10'    FA: Integer;'#10'    Stdcall: Integer;'#10'  end;', '', ['FA', 'Stdcall']),
    C('varCallconvLater', 'var'#10'  A: Integer;'#10'  Stdcall: Integer;'#10'  Cdecl: Integer;', '', ['A', 'Stdcall', 'Cdecl']),
    C('constCallconvLater', 'const'#10'  A = 1;'#10'  Stdcall = 2;', '', ['A', 'Stdcall']),
    C('varLibraryHint', 'var'#10'  C: Integer library;', '', ['C']),
    C('localVarDirword', 'procedure Q;', 'procedure Q;'#10'var'#10'  Platform: Integer;'#10'  Deprecated: Integer;'#10'  Stdcall: Integer;'#10 +
      '  Absolute: Integer;'#10'begin'#10'  Platform:= 1;'#10'  Stdcall:= Platform;'#10'end;', ['Q', 'Platform', 'Deprecated', 'Stdcall', 'Absolute']),
    C('outParam', 'procedure P(const Out: Integer);', 'procedure P(const Out: Integer);'#10'begin'#10'end;', ['P', 'Out']),
    C('paramDirword', PROC_R, PROC_R + #10'begin'#10'end;', ['R', 'Platform', 'Message', 'Name', 'Index', 'Read', 'Write', 'Default']),
    C('enumDirword', 'type'#10'  TE = (Platform, Deprecated, Library, Message, Stdcall, Register);', '',
      ['TE', 'Platform', 'Deprecated', 'Library', 'Message', 'Stdcall', 'Register']),
    C('propDirword', 'type'#10'  TP = class'#10'    function GetX: Integer;'#10'    property Platform: Integer read GetX;'#10 +
      '    property Stdcall: Integer read GetX;'#10'  end;', 'function TP.GetX: Integer;'#10'begin'#10'  Result:= 0;'#10'end;', ['GetX', 'Platform', 'Stdcall'])];
end;

function IdControl(const pC: TCase): string;
begin
  Result:= 'CONTROL ' + pC.Name + ': first name ' + pC.Want[0];
end;

function IdAssert(const pC: TCase): string;
begin
  Result:= 'ASSERT ' + pC.Name + ': every directive-word name is a symbol';
end;

procedure TDLT4ds2GrammarDirwordRemainderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2dirword');
  try
    var All: TArray<TCase>:= Cases;
    for var K: TCase in All do
      TT4s2.PutUnit(Fx, 'good', K.Name, K.Intf, K.Impl, #10#10);
    // positive control twin: the record case with a missing ':'
    TT4s2.PutUnit(Fx, 'bad', 'recCallconvLater', REC_INTF.Replace('A: Integer;', 'A Integer;'), '', #10#10);
    var Good: string:= Fx.P('good');
    var Bad: string:= Fx.P('bad');
    var Gdb: string:= TPath.Combine(Good, 'g.sqlite');
    var Bdb: string:= TPath.Combine(Bad, 'b.sqlite');
    FRec.Add(ID_IDX_GOOD, TT4s2.BuildDb(Fx, Good, Gdb) = 0, '');
    FRec.Add(ID_IDX_BAD, TT4s2.BuildDb(Fx, Bad, Bdb) = 0, '');
    var BadHits: TArray<TTwinFind>:= TT4s2.ParseHits(Fx, Bad, Bdb);
    FRec.Add(ID_CONTROL, Length(BadHits) > 0, 'count=' + IntToStr(Length(BadHits)));
    var Hits: TArray<TTwinFind>:= TT4s2.ParseHits(Fx, Good, Gdb);
    var Where: string:= '';
    for var H: TTwinFind in Hits do
      Where:= Where + (if Where = '' then '' else ',') + ChangeFileExt(H.FileName, '') + ':L' + IntToStr(H.Line);
    FRec.Add(ID_ZERO, Length(Hits) = 0, 'count=' + IntToStr(Length(Hits)) + ' ' + Where);
    Fx.Cwd:= Good;
    var Rows: TTwinRows:= TT4s2.SymRows(Fx, Gdb);
    for var K: TCase in All do
    begin
      var Mine: TArray<string>:= TT4s2.NamesOf(Rows, K.Name);
      FRec.Add(IdControl(K), TT4s2.HasName(Mine, K.Want[0]), '');
      var Missing: string:= '';
      for var I: Integer:= 1 to High(K.Want) do
        if not TT4s2.HasName(Mine, K.Want[I]) then
          Missing:= Missing + (if Missing = '' then '' else ',') + K.Want[I];
      FRec.Add(IdAssert(K), Missing = '', 'missing=' + Missing);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2GrammarDirwordRemainderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2GrammarDirwordRemainderTest.T1DirwordCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= [ID_IDX_GOOD, ID_IDX_BAD, ID_CONTROL, ID_ZERO];
  for var K: TCase in Cases do
    Ids:= Ids + [IdControl(K), IdAssert(K)];
  TC4Registry.Add('T1DirwordCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4ds2GrammarDirwordRemainderTest);

end.
